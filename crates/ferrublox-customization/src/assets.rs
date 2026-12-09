//! Portable validation of the supported file containers and immutable resource IDs.
use crate::{Error, Result};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

pub const BYTE_LIMIT: usize = 1024 * 1024;
pub const ASSET_LIMIT: usize = 32;
pub const LIBRARY_BYTES: usize = 24 * 1024 * 1024;
const CHUNK_LIMIT: usize = 1024;

#[derive(Clone, Copy, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Kind {
    Cursor,
    Sound,
    Visual,
}

impl Kind {
    const fn tag(self) -> u8 {
        match self {
            Self::Cursor => 1,
            Self::Sound => 2,
            Self::Visual => 3,
        }
    }

    pub const fn format(self) -> Format {
        match self {
            Self::Cursor | Self::Visual => Format::Png,
            Self::Sound => Format::Wav,
        }
    }

    fn accepts(self, bytes: &[u8]) -> bool {
        match self {
            Self::Cursor => png(bytes, 256).is_some(),
            Self::Visual => png(bytes, 2048).is_some(),
            Self::Sound => wav(bytes).is_some(),
        }
    }
}

#[derive(Clone, Copy, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Format {
    Png,
    Wav,
}

#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Asset {
    pub id: String,
    pub kind: Kind,
    pub name: String,
    pub format: Format,
    pub size: usize,
}

impl Asset {
    pub fn new(kind: Kind, name: String, bytes: &[u8]) -> Result<Self> {
        let name = crate::name(&name)?;
        if bytes.len() > BYTE_LIMIT {
            return Err(Error::large());
        }
        if !kind.accepts(bytes) {
            return Err(Error::new(
                "invalid_asset",
                "The file does not match the supported PNG or PCM WAV format.",
            ));
        }
        Ok(Self {
            id: digest(kind, bytes),
            kind,
            name,
            format: kind.format(),
            size: bytes.len(),
        })
    }

    pub fn valid_record(&self) -> bool {
        valid_asset_id(&self.id)
            && self.format == self.kind.format()
            && (1..=BYTE_LIMIT).contains(&self.size)
            && crate::name(&self.name).is_ok_and(|name| name == self.name)
    }

    pub fn matches_file(&self, bytes: &[u8]) -> bool {
        self.size == bytes.len() && self.id == digest(self.kind, bytes) && self.kind.accepts(bytes)
    }
}

pub fn valid_asset_id(id: &str) -> bool {
    id.len() == 64
        && id
            .bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

fn digest(kind: Kind, bytes: &[u8]) -> String {
    let mut digest = Sha256::new();
    digest.update([kind.tag()]);
    digest.update(bytes);
    format!("{:x}", digest.finalize())
}

pub fn encode(bytes: &[u8]) -> String {
    const DIGITS: &[u8; 16] = b"0123456789abcdef";
    let mut output = String::with_capacity(bytes.len() * 2);
    for &byte in bytes {
        output.push(DIGITS[usize::from(byte >> 4)] as char);
        output.push(DIGITS[usize::from(byte & 15)] as char);
    }
    output
}

pub fn decode(encoded: &str) -> Result<Vec<u8>> {
    if encoded.len() > BYTE_LIMIT * 2 {
        return Err(Error::large());
    }
    let bad = || Error::new("invalid_asset", "The file bytes are not hexadecimal.");
    if !encoded.len().is_multiple_of(2) {
        return Err(bad());
    }
    encoded
        .as_bytes()
        .as_chunks::<2>()
        .0
        .iter()
        .map(|pair| {
            let high = (pair[0] as char).to_digit(16).ok_or_else(bad)?;
            let low = (pair[1] as char).to_digit(16).ok_or_else(bad)?;
            Ok(((high << 4) | low) as u8)
        })
        .collect()
}

fn be_u32(bytes: &[u8], start: usize) -> Option<u32> {
    Some(u32::from_be_bytes(
        bytes.get(start..start + 4)?.try_into().ok()?,
    ))
}

fn le_u32(bytes: &[u8], start: usize) -> Option<u32> {
    Some(u32::from_le_bytes(
        bytes.get(start..start + 4)?.try_into().ok()?,
    ))
}

fn le_u16(bytes: &[u8], start: usize) -> Option<u16> {
    Some(u16::from_le_bytes(
        bytes.get(start..start + 2)?.try_into().ok()?,
    ))
}

const CRC_TABLE: [u32; 256] = {
    let mut table = [0; 256];
    let mut index = 0;
    while index < table.len() {
        let mut code = index as u32;
        let mut bit = 0;
        while bit < 8 {
            code = (code >> 1) ^ if code & 1 == 1 { 0xedb88320 } else { 0 };
            bit += 1;
        }
        table[index] = code;
        index += 1;
    }
    table
};

fn crc32(bytes: &[u8]) -> u32 {
    !bytes.iter().fold(!0, |crc, &byte| {
        let index = usize::from((crc as u8) ^ byte);
        (crc >> 8) ^ CRC_TABLE[index]
    })
}

fn valid_ihdr(header: &[u8], dimension: u32) -> Option<(u8, u8)> {
    if header.len() != 13
        || !(1..=dimension).contains(&be_u32(header, 0)?)
        || !(1..=dimension).contains(&be_u32(header, 4)?)
        || header[10] != 0
        || header[11] != 0
        || header[12] > 1
    {
        return None;
    }
    let depth = header[8];
    let color = header[9];
    match color {
        0 if matches!(depth, 1 | 2 | 4 | 8 | 16) => Some((depth, color)),
        2 | 4 | 6 if matches!(depth, 8 | 16) => Some((depth, color)),
        3 if matches!(depth, 1 | 2 | 4 | 8) => Some((depth, color)),
        _ => None,
    }
}

fn png(bytes: &[u8], dimension: u32) -> Option<()> {
    let mut remaining = bytes.strip_prefix(b"\x89PNG\r\n\x1a\n")?;
    let mut header = None;
    let mut palette = false;
    let mut image_bytes: usize = 0;
    let mut image_closed = false;
    let mut zlib_header = [0; 2];
    for index in 0..CHUNK_LIMIT {
        let length = usize::try_from(be_u32(remaining, 0)?).ok()?;
        let kind = remaining.get(4..8)?;
        if !kind.iter().all(u8::is_ascii_alphabetic) || !kind[2].is_ascii_uppercase() {
            return None;
        }
        let end = 8usize.checked_add(length)?;
        let body = remaining.get(8..end)?;
        let checksum = be_u32(remaining, end)?;
        if checksum != crc32(remaining.get(4..end)?) {
            return None;
        }
        remaining = remaining.get(end + 4..)?;
        if index == 0 {
            if kind != b"IHDR" {
                return None;
            }
            header = valid_ihdr(body, dimension);
            header?;
            continue;
        }
        let (depth, color) = header?;
        if kind != b"IDAT" && image_bytes > 0 {
            image_closed = true;
        }
        match kind {
            b"PLTE"
                if !palette
                    && image_bytes == 0
                    && matches!(color, 2 | 3 | 6)
                    && !body.is_empty()
                    && body.len().is_multiple_of(3)
                    && body.len() / 3 <= if color == 3 { 1 << depth } else { 256 } =>
            {
                palette = true;
            }
            b"IDAT" if !image_closed && (color != 3 || palette) => {
                let prefix = body.len().min(2usize.saturating_sub(image_bytes));
                if prefix > 0 {
                    zlib_header[image_bytes..image_bytes + prefix].copy_from_slice(&body[..prefix]);
                }
                image_bytes += body.len();
            }
            b"IEND"
                if body.is_empty()
                    && remaining.is_empty()
                    && image_bytes >= 6
                    && zlib_header[0] & 15 == 8
                    && zlib_header[0] >> 4 <= 7
                    && zlib_header[1] & 32 == 0
                    && u16::from_be_bytes(zlib_header).is_multiple_of(31) =>
            {
                return Some(());
            }
            // APNG resources are deliberately excluded from the static preview.
            b"acTL" | b"fcTL" | b"fdAT" => return None,
            _ if kind[0].is_ascii_uppercase() => return None,
            _ => (),
        }
    }
    None
}

fn wav(bytes: &[u8]) -> Option<()> {
    if !bytes.starts_with(b"RIFF")
        || bytes.get(8..12)? != b"WAVE"
        || usize::try_from(le_u32(bytes, 4)?).ok()? != bytes.len().checked_sub(8)?
    {
        return None;
    }
    let mut remaining = &bytes[12..];
    let mut format = None;
    let mut audio = false;
    for _ in 0..CHUNK_LIMIT {
        if remaining.is_empty() {
            return audio.then_some(());
        }
        let kind = remaining.get(..4)?;
        let length = usize::try_from(le_u32(remaining, 4)?).ok()?;
        let end = 8usize.checked_add(length)?;
        let body = remaining.get(8..end)?;
        remaining = remaining.get(end.checked_add(length & 1)?..)?;
        match kind {
            b"fmt " if format.is_none() && !audio => format = Some(wav_format(body)?),
            b"data" if !audio => {
                let (rate, frame_bytes) = format?;
                if length == 0
                    || !length.is_multiple_of(frame_bytes)
                    || length / frame_bytes > rate * 20
                {
                    return None;
                }
                audio = true;
            }
            b"fmt " | b"data" => return None,
            _ => (),
        }
    }
    None
}

fn wav_format(body: &[u8]) -> Option<(usize, usize)> {
    if !(body.len() == 16 || (body.len() == 18 && le_u16(body, 16)? == 0)) || le_u16(body, 0)? != 1
    {
        return None;
    }
    let channels = le_u16(body, 2)?;
    let rate = le_u32(body, 4)?;
    let bits = le_u16(body, 14)?;
    if !matches!(channels, 1 | 2)
        || !(8_000..=48_000).contains(&rate)
        || !matches!(bits, 8 | 16 | 24 | 32)
    {
        return None;
    }
    let frame_bytes = channels * (bits / 8);
    if frame_bytes != le_u16(body, 12)? || rate * u32::from(frame_bytes) != le_u32(body, 8)? {
        return None;
    }
    Some((rate as usize, usize::from(frame_bytes)))
}
