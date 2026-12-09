//! An app-owned draft and immutable snapshots. The platform supplies its own store root.
use crate::{
    Error, Result,
    document::{Document, LIMIT},
};
use serde::Serialize;
use sha2::{Digest, Sha256};
use std::fs::{self, File, OpenOptions};
use std::io::{ErrorKind, Read, Write};
use std::path::{Component, Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

const DRAFT: &str = "draft.json";
static TEMP_ID: AtomicU64 = AtomicU64::new(0);

fn unique() -> String {
    format!(
        "{}-{}",
        std::process::id(),
        TEMP_ID.fetch_add(1, Ordering::Relaxed)
    )
}

fn options() -> OpenOptions {
    let mut opts = OpenOptions::new();
    opts.read(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        opts.mode(0o600)
            .custom_flags(libc::O_NOFOLLOW | libc::O_NONBLOCK);
    }
    opts
}

fn check_file(path: &Path) -> Result<()> {
    match fs::symlink_metadata(path) {
        Ok(meta) if !meta.is_file() => Err(Error::unsafe_path()),
        Err(err) if err.kind() != ErrorKind::NotFound => Err(err.into()),
        _ => Ok(()),
    }
}

fn private_directory(path: &Path) -> Result<()> {
    let mut builder = fs::DirBuilder::new();
    #[cfg(unix)]
    {
        use std::os::unix::fs::DirBuilderExt;
        builder.mode(0o700);
    }
    match builder.create(path) {
        Ok(()) => (),
        Err(err) if err.kind() == ErrorKind::AlreadyExists => (),
        Err(err) => return Err(err.into()),
    }
    let metadata = fs::symlink_metadata(path)?;
    if !metadata.is_dir() {
        return Err(Error::unsafe_path());
    }
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        // Other local users must not be able to replace files or the store lock
        // inside an existing FerruBlox directory.
        if metadata.permissions().mode() & 0o022 != 0 {
            return Err(Error::unsafe_path());
        }
    }
    Ok(())
}

fn read_text(path: &Path) -> Result<Option<String>> {
    check_file(path)?;
    let file = match options().open(path) {
        Ok(file) => file,
        Err(err) if err.kind() == ErrorKind::NotFound => return Ok(None),
        Err(err) => return Err(err.into()),
    };
    let meta = file.metadata()?;
    if !meta.is_file() {
        return Err(Error::unsafe_path());
    }
    if meta.len() > LIMIT as u64 {
        return Err(Error::size());
    }
    let mut raw = Vec::with_capacity(meta.len() as usize);
    file.take(LIMIT as u64 + 1).read_to_end(&mut raw)?;
    if raw.len() > LIMIT {
        return Err(Error::size());
    }
    String::from_utf8(raw)
        .map(Some)
        .map_err(|_| Error::new("invalid_json", "The file is not UTF-8."))
}

fn digest(text: &str) -> String {
    format!("{:x}", Sha256::digest(text.as_bytes()))
}

#[derive(Serialize)]
pub struct State {
    pub revision: String,
    pub json: String,
    pub exists: bool,
    pub valid: bool,
}

#[derive(Serialize)]
pub struct Backup {
    pub id: String,
    pub created_ms: u64,
    pub revision: String,
}

impl Backup {
    // Version, timestamp, process-local nonce and digest are part of the immutable ID.
    fn from_id(id: &str) -> Option<Self> {
        // "v1", four separators, three decimal fields and a SHA-256 digest.
        if id.len() > 2 + 4 + 3 * 20 + 64 {
            return None;
        }
        let parts: Vec<_> = id.split('-').collect();
        if parts.len() != 5
            || parts[0] != "v1"
            || parts[4].len() != 64
            || !parts[4]
                .bytes()
                .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
            || !parts[1..4]
                .iter()
                .all(|v| !v.is_empty() && v.len() <= 20 && v.bytes().all(|b| b.is_ascii_digit()))
        {
            return None;
        }
        Some(Self {
            id: id.into(),
            created_ms: parts[1].parse().ok()?,
            revision: parts[4].into(),
        })
    }
}

struct TempFile(PathBuf);
impl Drop for TempFile {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.0);
    }
}

fn stage(dir: &Path, content: &[u8]) -> Result<TempFile> {
    loop {
        let path = dir.join(format!(".pending-{}", unique()));
        match options().create_new(true).write(true).open(&path) {
            Ok(mut file) => {
                let temp = TempFile(path);
                file.write_all(content)?;
                file.sync_all()?;
                return Ok(temp);
            }
            Err(err) if err.kind() == ErrorKind::AlreadyExists => continue,
            Err(err) => return Err(err.into()),
        }
    }
}

fn sync_directory(dir: &Path) -> Result<()> {
    #[cfg(unix)]
    File::open(dir)?.sync_all()?;
    #[cfg(not(unix))]
    let _ = dir;
    Ok(())
}

pub struct Store {
    root: PathBuf,
    _lock: File,
}
impl Store {
    pub fn open(path: &Path) -> Result<Self> {
        Self::open_area(path, "Config")
    }

    fn open_area(path: &Path, area: &str) -> Result<Self> {
        if !path.is_absolute()
            || path.file_name().is_none_or(|name| name != area)
            || path
                .parent()
                .is_none_or(|parent| !parent.ends_with("dev.posho.FerruBlox"))
            || path
                .components()
                .any(|part| matches!(part, Component::ParentDir))
        {
            return Err(Error::unsafe_path());
        }
        let app = path.parent().ok_or_else(Error::unsafe_path)?;
        let support = app
            .parent()
            .ok_or_else(Error::unsafe_path)?
            .canonicalize()?;
        if support.components().any(|part| {
            let name = part.as_os_str().to_string_lossy().to_ascii_lowercase();
            name.ends_with(".app")
                || name == "roblox"
                || name.starts_with("com.roblox.")
                || name == "dev.posho.ferrublox"
        }) {
            return Err(Error::unsafe_path());
        }
        let app = support.join("dev.posho.FerruBlox");
        private_directory(&app)?;
        let root = app.join(area);
        private_directory(&root)?;
        let lock_path = root.join(".lock");
        check_file(&lock_path)?;
        let lock = options()
            .write(true)
            .create(true)
            .truncate(false)
            .open(lock_path)?;
        if !lock.metadata()?.is_file() {
            return Err(Error::unsafe_path());
        }
        match lock.try_lock() {
            Ok(()) => (),
            Err(std::fs::TryLockError::WouldBlock) => {
                return Err(Error::new("busy", "Another request is using this store."));
            }
            Err(std::fs::TryLockError::Error(err)) => return Err(err.into()),
        }
        Ok(Store { root, _lock: lock })
    }

    pub fn state(&self) -> Result<State> {
        match read_text(&self.root.join(DRAFT))? {
            Some(json) => {
                let valid = Document::parse(&json).is_ok();
                Ok(State {
                    revision: digest(&json),
                    json,
                    exists: true,
                    valid,
                })
            }
            None => Ok(State {
                revision: "missing".into(),
                json: "{}".into(),
                exists: false,
                valid: true,
            }),
        }
    }

    fn check_revision(&self, expected: &str) -> Result<State> {
        let state = self.state()?;
        if state.revision != expected {
            return Err(Error::new(
                "external_change",
                "The draft changed. Reload it before writing.",
            ));
        }
        Ok(state)
    }

    fn backup_dir(&self) -> Result<PathBuf> {
        let dir = self.root.join("backups");
        private_directory(&dir)?;
        Ok(dir)
    }

    fn snapshot(&self, state: &State) -> Result<()> {
        if !state.exists {
            return Err(Error::new(
                "missing_draft",
                "Save a draft before making a backup.",
            ));
        }
        let dir = self.backup_dir()?;
        let temp = stage(&dir, state.json.as_bytes())?;
        loop {
            let ms = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .map_err(|_| Error::new("io_error", "System clock unavailable."))?
                .as_millis();
            let file = dir.join(format!("v1-{ms}-{}-{}.json", unique(), state.revision));
            match fs::hard_link(&temp.0, &file) {
                Ok(()) => break,
                Err(err) if err.kind() == ErrorKind::AlreadyExists => continue,
                Err(err) => return Err(err.into()),
            }
        }
        drop(temp);
        sync_directory(&dir)?;
        sync_directory(&self.root)
    }

    pub fn backups(&self) -> Result<Vec<Backup>> {
        let mut items = Vec::new();
        for entry in fs::read_dir(self.backup_dir()?)? {
            let entry = entry?;
            let name = entry.file_name();
            if let Some(item) = name
                .to_str()
                .and_then(|s| s.strip_suffix(".json"))
                .and_then(Backup::from_id)
            {
                if !entry.file_type()?.is_file() {
                    return Err(Error::unsafe_path());
                }
                items.push(item);
            }
        }
        items.sort_by(|a, b| {
            b.created_ms
                .cmp(&a.created_ms)
                .then_with(|| b.id.cmp(&a.id))
        });
        Ok(items)
    }

    pub fn backup(&self, expected: &str) -> Result<Vec<Backup>> {
        self.snapshot(&self.check_revision(expected)?)?;
        self.backups()
    }

    pub fn save(&self, json: &str, expected: &str) -> Result<State> {
        Document::parse(json)?;
        let current = self.check_revision(expected)?;
        if current.exists && current.json == json {
            return Ok(current);
        }
        let temp = stage(&self.root, json.as_bytes())?;
        if current.exists {
            self.snapshot(&current)?;
        }
        self.check_revision(expected)?;
        fs::rename(&temp.0, self.root.join(DRAFT))?;
        sync_directory(&self.root)?;
        self.state()
    }

    pub fn restore(&self, id: &str, expected: &str) -> Result<State> {
        let backup = Backup::from_id(id).ok_or_else(Error::unsafe_path)?;
        let path = self.backup_dir()?.join(format!("{}.json", backup.id));
        let corrupt = || Error::new("backup_corrupt", "The backup failed its integrity check.");
        let json = read_text(&path)
            .map_err(|e| match e.code {
                "invalid_json" | "too_large" => corrupt(),
                _ => e,
            })?
            .ok_or_else(|| Error::new("backup_missing", "The selected backup is missing."))?;
        if digest(&json) != backup.revision {
            return Err(corrupt());
        }
        Document::parse(&json).map_err(|_| corrupt())?;
        self.save(&json, expected)
    }
}

/// The data domains that share the guarded app-owned storage implementation.
pub enum AppArea {
    Customization,
    Library,
}

/// Locked, app-owned flat storage for a single data domain.
pub struct AppDirectory(Store);

impl AppDirectory {
    pub fn open(path: &Path, area: AppArea) -> Result<Self> {
        Store::open_area(
            path,
            match area {
                AppArea::Customization => "Customization",
                AppArea::Library => "Library",
            },
        )
        .map(Self)
    }

    fn path(&self, file: &str) -> Result<PathBuf> {
        // The engine generates these flat file names. Reject separators from
        // both platforms so a future adapter cannot turn an ID into a path.
        if file.is_empty()
            || file.len() > 128
            || file.starts_with('.')
            || !file
                .bytes()
                .all(|byte| byte.is_ascii_alphanumeric() || b".-_".contains(&byte))
        {
            return Err(Error::unsafe_path());
        }
        Ok(self.0.root.join(file))
    }

    pub fn read(&self, file: &str, limit: usize) -> Result<Option<Vec<u8>>> {
        let path = self.path(file)?;
        check_file(&path)?;
        let file = match options().open(path) {
            Ok(file) => file,
            Err(error) if error.kind() == ErrorKind::NotFound => return Ok(None),
            Err(error) => return Err(error.into()),
        };
        let metadata = file.metadata()?;
        if !metadata.is_file() {
            return Err(Error::unsafe_path());
        }
        if metadata.len() > limit as u64 {
            return Err(Error::size());
        }
        let mut bytes = Vec::with_capacity(metadata.len() as usize);
        file.take((limit as u64).saturating_add(1))
            .read_to_end(&mut bytes)?;
        if bytes.len() > limit {
            return Err(Error::size());
        }
        Ok(Some(bytes))
    }

    pub fn write(&self, file: &str, bytes: &[u8]) -> Result<()> {
        let target = self.path(file)?;
        check_file(&target)?;
        let temp = stage(&self.0.root, bytes)?;
        fs::rename(&temp.0, target)?;
        sync_directory(&self.0.root)
    }

    pub fn remove(&self, file: &str) -> Result<()> {
        let target = self.path(file)?;
        check_file(&target)?;
        match fs::remove_file(target) {
            Ok(()) => sync_directory(&self.0.root),
            Err(error) if error.kind() == ErrorKind::NotFound => Ok(()),
            Err(error) => Err(error.into()),
        }
    }

    pub fn files(&self) -> Result<Vec<String>> {
        let mut names = Vec::new();
        for entry in fs::read_dir(&self.0.root)? {
            let entry = entry?;
            if !entry.file_type()?.is_file() {
                continue;
            }
            if let Ok(name) = entry.file_name().into_string() {
                names.push(name);
            }
        }
        Ok(names)
    }
}
