//! Portable JSON validation, lossless editing, comparison, and app-owned storage.
#![forbid(unsafe_code)]

mod document;
mod store;

use document::Document;
use serde::{Deserialize, Deserializer, Serialize};
use serde_json::{Value, json, value::RawValue};
use std::{collections::BTreeMap, io, path::Path, sync::LazyLock};
use store::Store;
pub use store::{AppArea, AppDirectory};

pub const REQUEST_LIMIT: usize = 16 * 1024 * 1024;
const CATALOG_JSON: &str = include_str!("../../../assets/data/fastflags.json");

struct Catalog {
    data: Value,
    kinds: BTreeMap<String, String>,
}
fn catalog() -> &'static Catalog {
    static CATALOG: LazyLock<Catalog> = LazyLock::new(|| {
        let data: Value = serde_json::from_str(CATALOG_JSON).expect("valid embedded catalog");
        let kinds = data["entries"]
            .as_array()
            .expect("catalog entries")
            .iter()
            .map(|entry| {
                (
                    entry["id"].as_str().expect("flag id").to_owned(),
                    entry["type"].as_str().expect("flag type").to_owned(),
                )
            })
            .collect();
        Catalog { data, kinds }
    });
    &CATALOG
}

#[derive(Serialize, Debug)]
pub struct Error {
    code: &'static str,
    message: String,
}
type Result<T> = std::result::Result<T, Error>;
impl Error {
    pub fn code(&self) -> &'static str {
        self.code
    }

    pub fn message(&self) -> &str {
        &self.message
    }

    fn new(code: &'static str, message: impl Into<String>) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }
    fn size() -> Self {
        Self::new("too_large", "The input exceeds the size limit.")
    }
    fn unsafe_path() -> Self {
        Self::new("unsafe_path", "The storage path is not supported.")
    }
}
impl From<serde_json::Error> for Error {
    fn from(err: serde_json::Error) -> Self {
        Self::new(
            "invalid_json",
            format!(
                "Invalid configuration JSON at line {}, column {}: {}",
                err.line(),
                err.column(),
                err
            ),
        )
    }
}
impl From<io::Error> for Error {
    fn from(err: io::Error) -> Self {
        match err.kind() {
            io::ErrorKind::PermissionDenied => {
                Self::new("permission_denied", "Access to the local store was denied.")
            }
            _ => Self::new("io_error", format!("Local store error ({:?}).", err.kind())),
        }
    }
}

fn some_raw<'de, D: Deserializer<'de>>(
    de: D,
) -> std::result::Result<Option<&'de RawValue>, D::Error> {
    <&RawValue>::deserialize(de).map(Some)
}

// Serde's internally tagged enum buffers values, losing the original bytes.
// Decode visual edits from the original request to retain exact numeric spelling.
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct EditRequest<'a> {
    #[serde(rename = "op")]
    _op: String,
    json: String,
    key: String,
    #[serde(borrow, default, deserialize_with = "some_raw")]
    value: Option<&'a RawValue>,
}
#[derive(Deserialize)]
struct Operation {
    op: String,
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "lowercase", deny_unknown_fields)]
enum Request {
    Catalog,
    Parse {
        json: String,
    },
    Export {
        json: String,
    },
    Compare {
        base: String,
        json: String,
    },
    State {
        store: String,
    },
    Save {
        store: String,
        expected: String,
        json: String,
    },
    Backup {
        store: String,
        expected: String,
    },
    Backups {
        store: String,
    },
    Restore {
        store: String,
        expected: String,
        id: String,
    },
}

#[derive(Serialize)]
struct Success<T: Serialize> {
    ok: bool,
    data: T,
}
fn success<T: Serialize>(data: T) -> Result<String> {
    Ok(serde_json::to_string(&Success { ok: true, data })?)
}
#[derive(Serialize)]
struct Diff<'a> {
    changes: Vec<document::Change<'a>>,
}

/// Validates a local FastFlags draft without applying or rewriting it.
pub fn validate_draft(json: &str) -> Result<()> {
    Document::parse(json).map(|_| ())
}

fn dispatch(bytes: &[u8]) -> Result<String> {
    if bytes.len() > REQUEST_LIMIT {
        return Err(Error::size());
    }
    let invalid = |_| {
        Error::new(
            "invalid_request",
            "Unknown operation or invalid request fields.",
        )
    };
    let operation: Operation = serde_json::from_slice(bytes).map_err(invalid)?;
    if operation.op == "edit" {
        let req: EditRequest = serde_json::from_slice(bytes).map_err(invalid)?;
        let doc = Document::parse(&req.json)?;
        return success(json!({"json":doc.edit(req.key,req.value)?}));
    }
    let req: Request = serde_json::from_slice(bytes).map_err(invalid)?;
    match req {
        Request::Catalog => success(&catalog().data),
        Request::Parse { json } | Request::Export { json } => {
            Document::parse(&json)?;
            success(json!({ "json":json }))
        }
        Request::Compare { base, json } => {
            let changes = Document::parse(&base)?.compare(&Document::parse(&json)?)?;
            success(Diff { changes })
        }
        Request::State { store } => success(Store::open(Path::new(&store))?.state()?),
        Request::Save {
            store,
            expected,
            json,
        } => success(Store::open(Path::new(&store))?.save(&json, &expected)?),
        Request::Backup { store, expected } => {
            success(json!({"backups":Store::open(Path::new(&store))?.backup(&expected)?}))
        }
        Request::Backups { store } => {
            success(json!({"backups":Store::open(Path::new(&store))?.backups()?}))
        }
        Request::Restore {
            store,
            expected,
            id,
        } => success(Store::open(Path::new(&store))?.restore(&id, &expected)?),
    }
}

/// Processes a length-bounded UTF-8 request. The result is always a JSON envelope.
pub fn request(bytes: &[u8]) -> String {
    dispatch(bytes).unwrap_or_else(|error| json!({"ok":false, "error":error}).to_string())
}
