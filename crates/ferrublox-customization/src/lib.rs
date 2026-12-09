//! Portable profiles, presets and scoped user resources for FerruBlox itself.
//! This engine has no Player configuration, process or application APIs.
#![forbid(unsafe_code)]

mod assets;
mod profiles;

use assets::{Asset, Kind};
use ferrublox_config::{AppArea, AppDirectory};
use profiles::{Appearance, Draft, Library, Profile, SCHEMA};
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::{collections::BTreeSet, path::Path};

pub const REQUEST_LIMIT: usize = 20 * 1024 * 1024;
const PORTABLE_LIMIT: usize = 16 * 1024 * 1024;
const INDEX_LIMIT: usize = 8 * 1024 * 1024;
const INDEX: &str = "library.json";
const NAME_LIMIT: usize = 120;

#[derive(Debug, Serialize)]
struct Error {
    code: &'static str,
    message: String,
}

type Result<T> = std::result::Result<T, Error>;

impl Error {
    fn new(code: &'static str, message: impl Into<String>) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }

    fn large() -> Self {
        Self::new("too_large", "The file or request exceeds the size limit.")
    }

    fn full() -> Self {
        Self::new(
            "store_full",
            "The local customization library has reached its limit.",
        )
    }

    fn invalid_request() -> Self {
        Self::new(
            "invalid_request",
            "The operation or its fields are invalid.",
        )
    }

    fn corrupt() -> Self {
        Self::new(
            "store_corrupt",
            "The local customization library is invalid.",
        )
    }
}

impl From<ferrublox_config::Error> for Error {
    fn from(error: ferrublox_config::Error) -> Self {
        Self::new(error.code(), error.message())
    }
}

fn name(text: &str) -> Result<String> {
    let text = text.trim();
    if text.is_empty()
        || text.len() > NAME_LIMIT
        || text == "."
        || text == ".."
        || text
            .chars()
            .any(|character| character.is_control() || matches!(character, '/' | '\\' | ':'))
    {
        return Err(Error::new(
            "invalid_name",
            "Use a display name without path separators or controls.",
        ));
    }
    Ok(text.into())
}

#[derive(Deserialize)]
struct Request {
    root: String,
    #[serde(flatten)]
    action: Action,
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case", deny_unknown_fields)]
enum Action {
    State {},
    Profile {
        id: String,
    },
    Create {
        name: String,
        appearance: Appearance,
        fastflags_json: Option<String>,
        #[serde(default)]
        asset_ids: Vec<String>,
        #[serde(default)]
        notes: String,
    },
    Update {
        id: String,
        name: String,
        appearance: Appearance,
        fastflags_json: Option<String>,
        #[serde(default)]
        asset_ids: Vec<String>,
        #[serde(default)]
        notes: String,
    },
    Rename {
        id: String,
        name: String,
    },
    Duplicate {
        id: String,
        name: String,
    },
    Activate {
        id: String,
    },
    Delete {
        id: String,
    },
    RestoreDefaults {
        id: String,
    },
    ResetActive {},
    Backup {
        id: String,
    },
    RestoreBackup {
        id: String,
    },
    DeleteBackup {
        id: String,
    },
    ImportAsset {
        kind: Kind,
        name: String,
        bytes_hex: String,
    },
    Asset {
        id: String,
    },
    DeleteAsset {
        id: String,
    },
    ImportProfile {
        json: String,
    },
    ExportProfile {
        id: String,
    },
}

#[derive(Serialize)]
struct Success<T> {
    ok: bool,
    value: T,
}

fn success<T: Serialize>(value: T) -> Result<String> {
    serde_json::to_string(&Success { ok: true, value }).map_err(|_| Error::corrupt())
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct PortableAsset {
    id: String,
    kind: Kind,
    name: String,
    format: assets::Format,
    size: usize,
    bytes_hex: String,
}

impl PortableAsset {
    fn export(asset: &Asset, bytes: &[u8]) -> Self {
        Self {
            id: asset.id.clone(),
            kind: asset.kind,
            name: asset.name.clone(),
            format: asset.format,
            size: asset.size,
            bytes_hex: assets::encode(bytes),
        }
    }

    fn into_blob(self) -> Result<Blob> {
        let bytes = assets::decode(&self.bytes_hex)?;
        let asset = Asset::new(self.kind, self.name, &bytes)?;
        if self.id != asset.id || self.format != asset.format || self.size != asset.size {
            return Err(Error::new(
                "asset_corrupt",
                "The resource metadata does not match the file.",
            ));
        }
        Ok(Blob { asset, bytes })
    }
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct PortableProfile {
    schema: u32,
    profile: Draft,
    assets: Vec<PortableAsset>,
}

struct Blob {
    asset: Asset,
    bytes: Vec<u8>,
}

struct LocalLibrary {
    files: AppDirectory,
    library: Library,
}

impl LocalLibrary {
    fn open(root: &Path) -> Result<Self> {
        let files = AppDirectory::open(root, AppArea::Customization)?;
        let mut library = match files.read(INDEX, INDEX_LIMIT) {
            Ok(Some(bytes)) => serde_json::from_slice(&bytes).map_err(|_| Error::corrupt())?,
            Ok(None) => Library::default(),
            Err(error) if error.code() == "too_large" => return Err(Error::corrupt()),
            Err(error) => return Err(error.into()),
        };
        library.validate()?;
        Ok(Self { files, library })
    }

    fn encode_index(&self) -> Result<Vec<u8>> {
        let bytes = serde_json::to_vec(&self.library).map_err(|_| Error::corrupt())?;
        if bytes.len() > INDEX_LIMIT {
            return Err(Error::full());
        }
        Ok(bytes)
    }

    fn save<T: Serialize>(&self, value: T) -> Result<String> {
        let bytes = self.encode_index()?;
        self.files.write(INDEX, &bytes)?;
        success(value)
    }

    fn attach_asset(&mut self, candidate: &Asset) -> Result<Asset> {
        if let Some(asset) = self
            .library
            .assets
            .iter()
            .find(|asset| asset.id == candidate.id)
        {
            return Ok(asset.clone());
        }
        let bytes: usize = self.library.assets.iter().map(|asset| asset.size).sum();
        if self.library.assets.len() >= assets::ASSET_LIMIT
            || bytes + candidate.size > assets::LIBRARY_BYTES
        {
            return Err(Error::full());
        }
        self.library.assets.push(candidate.clone());
        Ok(candidate.clone())
    }

    fn prepare_blobs(&self, blobs: &[Blob]) -> Result<()> {
        // Blobs whose manifests did not commit are safe to reclaim on the next
        // import. Only syntactically valid generated file names are eligible.
        for name in self.files.files()? {
            if let Some(id) = name.strip_suffix(".asset")
                && assets::valid_asset_id(id)
                && !self.library.assets.iter().any(|asset| asset.id == id)
            {
                self.files.remove(&name)?;
            }
        }
        for blob in blobs {
            let file = asset_file(&blob.asset.id);
            match self.files.read(&file, assets::BYTE_LIMIT) {
                Ok(Some(bytes)) if bytes == blob.bytes => (),
                Ok(_) => self.files.write(&file, &blob.bytes)?,
                Err(error) if error.code() == "too_large" => {
                    self.files.write(&file, &blob.bytes)?
                }
                Err(error) => return Err(error.into()),
            }
        }
        Ok(())
    }

    fn read_asset(&self, id: &str) -> Result<(&Asset, Vec<u8>)> {
        let asset = self
            .library
            .assets
            .iter()
            .find(|asset| asset.id == id)
            .ok_or_else(|| Error::new("missing_asset", "The resource does not exist."))?;
        let corrupt = || Error::new("asset_corrupt", "The resource failed its integrity check.");
        let bytes = match self.files.read(&asset_file(id), assets::BYTE_LIMIT) {
            Ok(Some(bytes)) if asset.matches_file(&bytes) => bytes,
            Ok(_) => return Err(corrupt()),
            Err(error) if error.code() == "too_large" => return Err(corrupt()),
            Err(error) => return Err(error.into()),
        };
        Ok((asset, bytes))
    }

    fn asset_with_bytes(&self, id: &str) -> Result<PortableAsset> {
        let (asset, bytes) = self.read_asset(id)?;
        Ok(PortableAsset::export(asset, &bytes))
    }

    fn import_asset(&mut self, kind: Kind, name: String, encoded: String) -> Result<String> {
        let bytes = assets::decode(&encoded)?;
        let blob = Blob {
            asset: Asset::new(kind, name, &bytes)?,
            bytes,
        };
        let asset = self.attach_asset(&blob.asset)?;
        let index = self.encode_index()?;
        self.prepare_blobs(&[blob])?;
        self.files.write(INDEX, &index)?;
        success(asset)
    }

    fn export_profile(&self, id: &str) -> Result<String> {
        let profile = self.library.profile(id)?.draft;
        let assets = profile
            .asset_ids
            .iter()
            .map(|id| self.asset_with_bytes(id))
            .collect::<Result<_>>()?;
        let portable = PortableProfile {
            schema: SCHEMA,
            profile,
            assets,
        };
        let text = serde_json::to_string_pretty(&portable).map_err(|_| Error::corrupt())?;
        if text.len() > PORTABLE_LIMIT {
            return Err(Error::large());
        }
        success(json!({ "json": text }))
    }

    fn import_profile(&mut self, source: &str) -> Result<String> {
        if source.len() > PORTABLE_LIMIT {
            return Err(Error::large());
        }
        let mut portable: PortableProfile = serde_json::from_str(source).map_err(|_| {
            Error::new(
                "invalid_json",
                "The file is not a valid portable customization document.",
            )
        })?;
        if portable.schema != SCHEMA {
            return Err(Error::new(
                "unsupported_schema",
                "The profile version is not supported.",
            ));
        }
        portable.profile.validate()?;
        if portable.assets.len() != portable.profile.asset_ids.len() {
            return Err(Error::new(
                "invalid_reference",
                "The imported resources do not match the profile references.",
            ));
        }
        let all_ids = portable
            .profile
            .asset_ids
            .iter()
            .map(String::as_str)
            .collect::<BTreeSet<_>>();
        let payload_ids = portable
            .assets
            .iter()
            .map(|asset| asset.id.as_str())
            .collect::<BTreeSet<_>>();
        if all_ids != payload_ids {
            return Err(Error::new(
                "invalid_reference",
                "The imported resources do not match the profile references.",
            ));
        }
        let blobs = portable
            .assets
            .into_iter()
            .map(PortableAsset::into_blob)
            .collect::<Result<Vec<_>>>()?;
        for blob in &blobs {
            self.attach_asset(&blob.asset)?;
        }
        let profile = self.library.insert(portable.profile, true)?;
        let index = self.encode_index()?;
        self.prepare_blobs(&blobs)?;
        self.files.write(INDEX, &index)?;
        success(profile)
    }

    fn restore_backup(&mut self, id: &str) -> Result<Profile> {
        let draft = self.library.backup_draft(id)?;
        for id in &draft.asset_ids {
            self.read_asset(id)?;
        }
        self.library.insert(draft, true)
    }

    fn execute(mut self, action: Action) -> Result<String> {
        match action {
            Action::State {} => success(self.library.state()),
            Action::Profile { id } => success(self.library.profile(&id)?),
            Action::Create {
                name,
                appearance,
                fastflags_json,
                asset_ids,
                notes,
            } => {
                let profile = self.library.insert(
                    Draft {
                        name,
                        appearance,
                        fastflags_json,
                        asset_ids,
                        notes,
                    },
                    false,
                )?;
                self.save(profile)
            }
            Action::Update {
                id,
                name,
                appearance,
                fastflags_json,
                asset_ids,
                notes,
            } => {
                let profile = self.library.update(
                    &id,
                    Draft {
                        name,
                        appearance,
                        fastflags_json,
                        asset_ids,
                        notes,
                    },
                )?;
                self.save(profile)
            }
            Action::Rename { id, name } => {
                let profile = self.library.rename(&id, name)?;
                self.save(profile)
            }
            Action::Duplicate { id, name } => {
                let profile = self.library.duplicate(&id, name)?;
                self.save(profile)
            }
            Action::Activate { id } => {
                let profile = self.library.activate(&id)?;
                self.save(profile)
            }
            Action::Delete { id } => {
                self.library.delete(&id)?;
                self.save(self.library.state())
            }
            Action::RestoreDefaults { id } => {
                let profile = self.library.restore_defaults(&id)?;
                self.save(profile)
            }
            Action::ResetActive {} => {
                let profile = self.library.activate(profiles::DEFAULT_ID)?;
                self.save(profile)
            }
            Action::Backup { id } => {
                let answer = success(self.library.backup(&id)?)?;
                self.files.write(INDEX, &self.encode_index()?)?;
                Ok(answer)
            }
            Action::RestoreBackup { id } => {
                let profile = self.restore_backup(&id)?;
                self.save(profile)
            }
            Action::DeleteBackup { id } => {
                self.library.delete_backup(&id)?;
                self.save(self.library.state())
            }
            Action::ImportAsset {
                kind,
                name,
                bytes_hex,
            } => self.import_asset(kind, name, bytes_hex),
            Action::Asset { id } => success(self.asset_with_bytes(&id)?),
            Action::DeleteAsset { id } => {
                self.library.remove_asset(&id)?;
                let result = self.save(self.library.state())?;
                // Committing metadata first leaves no dangling reference if an
                // interrupted deletion leaves a private blob on disk.
                let _ = self.files.remove(&asset_file(&id));
                Ok(result)
            }
            Action::ImportProfile { json } => self.import_profile(&json),
            Action::ExportProfile { id } => self.export_profile(&id),
        }
    }
}

fn asset_file(id: &str) -> String {
    format!("{id}.asset")
}

fn dispatch(bytes: &[u8]) -> Result<String> {
    if bytes.len() > REQUEST_LIMIT {
        return Err(Error::large());
    }
    let request: Request = serde_json::from_slice(bytes).map_err(|_| Error::invalid_request())?;
    LocalLibrary::open(Path::new(&request.root))?.execute(request.action)
}

/// Applies one local customization request and returns an owned JSON envelope.
pub fn request(bytes: &[u8]) -> String {
    dispatch(bytes).unwrap_or_else(|error| json!({ "ok": false, "error": error }).to_string())
}
