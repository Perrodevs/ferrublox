//! Local experience favorites, collections and evidence-based launch history.
//! The library never performs network requests or opens an application.
#![forbid(unsafe_code)]

mod input;
mod state;

use ferrublox_config::{AppArea, AppDirectory};
use serde::{Deserialize, Serialize};
use serde_json::json;
use state::{History, Library};
use std::path::Path;

pub const REQUEST_LIMIT: usize = 32 * 1_024;
const STORE_LIMIT: usize = 256 * 1_024;
const INDEX: &str = "library.json";

type Result<T> = std::result::Result<T, Error>;

#[derive(Serialize)]
struct Error {
    code: &'static str,
    message: String,
}

impl Error {
    fn new(code: &'static str, message: impl Into<String>) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }

    fn corrupt() -> Self {
        Self::new("store_corrupt", "The local experience library is invalid.")
    }

    fn invalid_request() -> Self {
        Self::new("invalid_request", "The command or its fields are invalid.")
    }
}

impl From<ferrublox_config::Error> for Error {
    fn from(error: ferrublox_config::Error) -> Self {
        Self::new(error.code(), error.message())
    }
}

#[derive(Deserialize)]
struct Request {
    root: Option<String>,
    #[serde(flatten)]
    command: Command,
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case", deny_unknown_fields)]
enum Command {
    Parse {
        input: String,
    },
    State {},
    Favorite {
        place_id: u64,
        enabled: bool,
    },
    CreateCollection {
        name: String,
    },
    RenameCollection {
        id: String,
        name: String,
    },
    RemoveCollection {
        id: String,
    },
    CollectionMember {
        id: String,
        place_id: u64,
        enabled: bool,
    },
    SetHistory {
        enabled: bool,
    },
    Record {
        entry: History,
    },
    RemoveHistory {
        id: String,
    },
    ClearHistory {},
    AssociatePerformance {
        id: String,
        performance_id: String,
        duration_ms: Option<u64>,
    },
    DisassociatePerformance {
        performance_id: String,
    },
}

fn execute(request: Request) -> Result<String> {
    if let Command::Parse { input } = request.command {
        let place_id = input::parse(&input).ok_or_else(|| {
            Error::new(
                "invalid_place",
                "Enter a positive Place ID or an official Roblox experience URL.",
            )
        })?;
        return Ok(json!({"ok": true, "value": {"place_id": place_id}}).to_string());
    }

    let root = request.root.ok_or_else(Error::invalid_request)?;
    let files = AppDirectory::open(Path::new(&root), AppArea::Library)?;
    let mut state = match files.read(INDEX, STORE_LIMIT) {
        Ok(Some(bytes)) => serde_json::from_slice(&bytes).map_err(|_| Error::corrupt())?,
        Ok(None) => Library::default(),
        Err(error) if error.code() == "too_large" => return Err(Error::corrupt()),
        Err(error) => return Err(error.into()),
    };
    if !state.is_valid() {
        return Err(Error::corrupt());
    }
    if state.apply(request.command)? {
        let data = serde_json::to_vec(&state).map_err(|_| Error::corrupt())?;
        if data.len() > STORE_LIMIT {
            return Err(Error::new("store_full", "The experience library is full."));
        }
        files.write(INDEX, &data)?;
    }
    Ok(json!({ "ok": true, "value": state.view() }).to_string())
}

pub fn request(bytes: &[u8]) -> String {
    let result = if bytes.len() > REQUEST_LIMIT {
        Err(Error::new(
            "too_large",
            "The command exceeds the size limit.",
        ))
    } else {
        serde_json::from_slice(bytes)
            .map_err(|_| Error::invalid_request())
            .and_then(execute)
    };
    result.unwrap_or_else(|error| json!({"ok": false, "error": error}).to_string())
}
