//! Validate configuration documents and preserve the bytes of untouched values.
use crate::{Error, Result, catalog};
use serde::de::{MapAccess, Visitor};
use serde::{Deserialize, Deserializer, Serialize};
use serde_json::value::RawValue;
use std::collections::{BTreeMap, BTreeSet};
use std::fmt;

pub const LIMIT: usize = 1024 * 1024;
type Fields<'a> = BTreeMap<String, &'a RawValue>;
pub struct Document<'a>(Fields<'a>);

struct UniqueFields;
impl<'de> Visitor<'de> for UniqueFields {
    type Value = Document<'de>;
    fn expecting(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("an object with unique keys")
    }
    fn visit_map<M: MapAccess<'de>>(
        self,
        mut map: M,
    ) -> std::result::Result<Self::Value, M::Error> {
        let mut fields = BTreeMap::new();
        while let Some((key, value)) = map.next_entry::<String, &'de RawValue>()? {
            if fields.insert(key, value).is_some() {
                return Err(serde::de::Error::custom("duplicate object key"));
            }
        }
        Ok(Document(fields))
    }
}

impl<'de> Deserialize<'de> for Document<'de> {
    fn deserialize<D: Deserializer<'de>>(de: D) -> std::result::Result<Self, D::Error> {
        de.deserialize_map(UniqueFields)
    }
}

#[derive(PartialEq)]
enum Semantic {
    Object(BTreeMap<String, Semantic>),
    Array(Vec<Semantic>),
    String(String),
    Number(String, String),
    Literal(String),
}

// The decimal exponent can itself exceed machine integer precision. The adjustment
// for decimal point and trailing zeroes is bounded by the 1 MiB document limit.
fn shifted_exponent(exponent: &str, shift: i64) -> String {
    let negative = exponent.starts_with('-');
    let magnitude = exponent
        .trim_start_matches(['-', '+'])
        .trim_start_matches('0');
    if magnitude.len() <= 17 {
        let value = magnitude.parse::<i64>().unwrap_or(0);
        return ((if negative { -value } else { value }) + shift).to_string();
    }
    let mut carry = if negative { -shift } else { shift };
    let mut digits = Vec::with_capacity(magnitude.len() + 2);
    for digit in magnitude.bytes().rev() {
        let sum = i64::from(digit - b'0') + carry;
        digits.push(b'0' + sum.rem_euclid(10) as u8);
        carry = sum.div_euclid(10);
    }
    if carry != 0 {
        digits.push(b'0' + carry as u8);
    }
    while digits.last() == Some(&b'0') {
        digits.pop();
    }
    if negative {
        digits.push(b'-');
    }
    digits.reverse();
    String::from_utf8(digits).expect("ASCII decimal exponent")
}

fn number(text: &str) -> Semantic {
    let (mantissa, exponent) = text.split_once(['e', 'E']).unwrap_or((text, "0"));
    let fraction_len = mantissa
        .split_once('.')
        .map_or(0, |(_, fraction)| fraction.len());
    let digits = mantissa.trim_start_matches('-').replace('.', "");
    let digits = digits.trim_start_matches('0');
    let significant = digits.trim_end_matches('0');
    if significant.is_empty() {
        return Semantic::Number("0".into(), "0".into());
    }
    let coefficient = if mantissa.starts_with('-') {
        format!("-{significant}")
    } else {
        significant.into()
    };
    let shift = (digits.len() - significant.len()) as i64 - fraction_len as i64;
    Semantic::Number(coefficient, shifted_exponent(exponent, shift))
}

fn validate(raw: &RawValue, depth: usize) -> Result<()> {
    if depth > 64 {
        return Err(Error::new(
            "invalid_json",
            "JSON nesting exceeds 64 levels.",
        ));
    }
    let text = raw.get();
    match text.as_bytes()[0] {
        b'{' => {
            let object: Document = serde_json::from_str(text)?;
            for value in object.0.into_values() {
                validate(value, depth + 1)?;
            }
        }
        b'[' => {
            let values: Vec<&RawValue> = serde_json::from_str(text)?;
            for value in values {
                validate(value, depth + 1)?;
            }
        }
        // RawValue checks escape syntax, but only string decoding checks that
        // escaped UTF-16 surrogates are paired.
        b'"' if text.as_bytes().contains(&b'\\') => {
            serde_json::from_str::<String>(text)?;
        }
        _ => {}
    }
    Ok(())
}

// Normalize only when comparing already validated values with different source bytes.
fn semantic(raw: &RawValue) -> Result<Semantic> {
    let text = raw.get();
    match text.as_bytes()[0] {
        b'{' => {
            let object: Document = serde_json::from_str(text)?;
            let mut fields = BTreeMap::new();
            for (key, value) in object.0 {
                fields.insert(key, semantic(value)?);
            }
            Ok(Semantic::Object(fields))
        }
        b'[' => {
            let values: Vec<&RawValue> = serde_json::from_str(text)?;
            Ok(Semantic::Array(
                values.into_iter().map(semantic).collect::<Result<_>>()?,
            ))
        }
        b'"' => Ok(Semantic::String(serde_json::from_str(text)?)),
        b'-' | b'0'..=b'9' => Ok(number(text)),
        _ => Ok(Semantic::Literal(text.to_owned())),
    }
}

fn matches_type(raw: &RawValue, kind: &str) -> bool {
    let text = raw.get();
    match kind {
        "boolean" => matches!(text, "true" | "false"),
        "integer" => text
            .trim_start_matches('-')
            .bytes()
            .all(|v| v.is_ascii_digit()),
        "string" => text.starts_with('"'),
        _ => false,
    }
}

impl<'a> Document<'a> {
    pub fn parse(text: &'a str) -> Result<Self> {
        if text.len() > LIMIT {
            return Err(Error::size());
        }
        let doc: Document = serde_json::from_str(text)?;
        for (key, raw) in &doc.0 {
            validate(raw, 1)?;
            if let Some(kind) = catalog().kinds.get(key)
                && !matches_type(raw, kind)
            {
                return Err(Error::new(
                    "invalid_type",
                    format!("{key} requires a JSON {kind}."),
                ));
            }
        }
        Ok(doc)
    }

    pub fn edit(mut self, key: String, value: Option<&'a RawValue>) -> Result<String> {
        if let Some(raw) = value {
            if !["boolean", "integer", "string"]
                .iter()
                .any(|kind| matches_type(raw, kind))
            {
                return Err(Error::new(
                    "invalid_type",
                    "Visual edits require a boolean, integer, or string.",
                ));
            }
            self.0.insert(key, raw);
        } else {
            self.0.remove(&key);
        }
        let json = serde_json::to_string_pretty(&self.0)?;
        Document::parse(&json)?;
        Ok(json)
    }

    pub fn compare(&self, next: &Self) -> Result<Vec<Change<'a>>> {
        let mut changes = Vec::new();
        let keys: BTreeSet<_> = self.0.keys().chain(next.0.keys()).collect();
        for key in keys {
            let before = self.0.get(key).copied();
            let after = next.0.get(key).copied();
            let kind = match (before, after) {
                (Some(left), Some(right))
                    if left.get() == right.get() || semantic(left)? == semantic(right)? =>
                {
                    continue;
                }
                (Some(_), Some(_)) => "changed",
                (Some(_), None) => "removed",
                (None, Some(_)) => "added",
                (None, None) => unreachable!(),
            };
            changes.push(Change {
                key: key.clone(),
                kind,
                before,
                after,
                before_json: before.map(RawValue::get),
                after_json: after.map(RawValue::get),
            });
        }
        Ok(changes)
    }
}

#[derive(Serialize)]
pub struct Change<'a> {
    key: String,
    kind: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    before: Option<&'a RawValue>,
    #[serde(skip_serializing_if = "Option::is_none")]
    after: Option<&'a RawValue>,
    #[serde(skip_serializing_if = "Option::is_none")]
    before_json: Option<&'a str>,
    #[serde(skip_serializing_if = "Option::is_none")]
    after_json: Option<&'a str>,
}
