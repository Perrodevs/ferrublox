use crate::{Error, Result, assets};
use serde::{Deserialize, Serialize};
use std::collections::BTreeSet;
use std::time::{SystemTime, UNIX_EPOCH};

pub const PROFILE_LIMIT: usize = 32;
pub const BACKUP_LIMIT: usize = 24;
pub const PROFILE_ASSET_LIMIT: usize = 6;
pub const NOTES_LIMIT: usize = 4096;
pub const SCHEMA: u32 = 1;
pub const DEFAULT_ID: &str = "default";

#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Theme {
    #[default]
    System,
    Light,
    Dark,
}

#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Accent {
    #[default]
    Orange,
    Blue,
    Teal,
    Violet,
}

#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Density {
    #[default]
    Standard,
    Compact,
}

#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Bootstrapper {
    #[default]
    Fluent,
    Classic,
    Midnight,
    Minimal,
    Retro,
}

#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Appearance {
    pub theme: Theme,
    pub accent: Accent,
    pub density: Density,
    pub reduce_motion: bool,
    pub bootstrapper: Bootstrapper,
}

#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Draft {
    pub name: String,
    pub appearance: Appearance,
    #[serde(default)]
    pub fastflags_json: Option<String>,
    #[serde(default)]
    pub asset_ids: Vec<String>,
    #[serde(default)]
    pub notes: String,
}

impl Draft {
    fn for_preset(name: &str, appearance: Appearance) -> Self {
        Self {
            name: name.into(),
            appearance,
            fastflags_json: None,
            asset_ids: Vec::new(),
            notes: String::new(),
        }
    }

    pub fn validate(&mut self) -> Result<()> {
        self.name = crate::name(&self.name)?;
        if self.notes.len() > NOTES_LIMIT
            || self
                .notes
                .chars()
                .any(|c| c.is_control() && !matches!(c, '\r' | '\n' | '\t'))
        {
            return Err(Error::new(
                "invalid_notes",
                "Notes must be plain text up to 4096 bytes.",
            ));
        }
        if self.asset_ids.len() > PROFILE_ASSET_LIMIT {
            return Err(Error::new(
                "too_large",
                "A profile may link at most six resources.",
            ));
        }
        let mut unique = BTreeSet::new();
        if self
            .asset_ids
            .iter()
            .any(|id| !assets::valid_asset_id(id) || !unique.insert(id))
        {
            return Err(Error::new(
                "invalid_reference",
                "A resource reference is invalid or duplicated.",
            ));
        }
        if let Some(json) = &self.fastflags_json {
            ferrublox_config::validate_draft(json).map_err(|error| {
                if error.code() == "too_large" {
                    Error::large()
                } else {
                    Error::new("invalid_fastflags", "The FastFlags draft is not valid.")
                }
            })?;
        }
        Ok(())
    }

    pub fn validate_links(&self, assets: &[assets::Asset]) -> Result<()> {
        if self
            .asset_ids
            .iter()
            .any(|id| !assets.iter().any(|asset| asset.id == *id))
        {
            return Err(Error::new(
                "invalid_reference",
                "The profile references a missing resource.",
            ));
        }
        Ok(())
    }
}

#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Record {
    pub id: String,
    pub draft: Draft,
}

#[derive(Serialize)]
pub struct Profile {
    pub id: String,
    pub preset: bool,
    #[serde(flatten)]
    pub draft: Draft,
}

#[derive(Serialize)]
pub struct Summary<'a> {
    pub id: &'a str,
    pub name: &'a str,
    pub preset: bool,
}

#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Backup {
    pub id: String,
    pub created_ms: u64,
    pub draft: Draft,
}

#[derive(Serialize)]
pub struct BackupSummary<'a> {
    pub id: &'a str,
    pub name: &'a str,
    pub created_ms: u64,
}

impl Backup {
    fn summary(&self) -> BackupSummary<'_> {
        BackupSummary {
            id: &self.id,
            name: &self.draft.name,
            created_ms: self.created_ms,
        }
    }
}

#[derive(Serialize)]
pub struct State<'a> {
    pub active_id: &'a str,
    pub profiles: Vec<Summary<'a>>,
    pub assets: &'a [assets::Asset],
    pub backups: Vec<BackupSummary<'a>>,
}

struct Preset {
    id: &'static str,
    name: &'static str,
    theme: Theme,
    density: Density,
    reduce_motion: bool,
    bootstrapper: Bootstrapper,
}

const PRESETS: [Preset; 4] = [
    Preset {
        id: DEFAULT_ID,
        name: "Default",
        theme: Theme::System,
        density: Density::Standard,
        reduce_motion: false,
        bootstrapper: Bootstrapper::Fluent,
    },
    Preset {
        id: "classic",
        name: "Classic",
        theme: Theme::Light,
        density: Density::Standard,
        reduce_motion: false,
        bootstrapper: Bootstrapper::Classic,
    },
    Preset {
        id: "midnight",
        name: "Midnight",
        theme: Theme::Dark,
        density: Density::Standard,
        reduce_motion: false,
        bootstrapper: Bootstrapper::Midnight,
    },
    Preset {
        id: "minimal",
        name: "Minimal",
        theme: Theme::System,
        density: Density::Compact,
        reduce_motion: true,
        bootstrapper: Bootstrapper::Minimal,
    },
];

impl Preset {
    fn profile(&self) -> Profile {
        let appearance = Appearance {
            theme: self.theme,
            accent: Accent::Orange,
            density: self.density,
            reduce_motion: self.reduce_motion,
            bootstrapper: self.bootstrapper,
        };
        Profile {
            id: self.id.into(),
            preset: true,
            draft: Draft::for_preset(self.name, appearance),
        }
    }
}

fn preset(id: &str) -> Option<&'static Preset> {
    PRESETS.iter().find(|preset| preset.id == id)
}

fn number_id(id: &str, prefix: &str) -> Option<u64> {
    let digits = id.strip_prefix(prefix)?;
    if digits.is_empty() || digits.starts_with('0') || !digits.bytes().all(|n| n.is_ascii_digit()) {
        return None;
    }
    digits.parse().ok()
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub struct Library {
    pub schema: u32,
    active_id: String,
    next_id: u64,
    profiles: Vec<Record>,
    pub assets: Vec<assets::Asset>,
    backups: Vec<Backup>,
}

impl Default for Library {
    fn default() -> Self {
        Self {
            schema: SCHEMA,
            active_id: DEFAULT_ID.into(),
            next_id: 1,
            profiles: Vec::new(),
            assets: Vec::new(),
            backups: Vec::new(),
        }
    }
}

impl Library {
    pub fn validate(&mut self) -> Result<()> {
        if self.schema != SCHEMA {
            return Err(Error::new(
                "unsupported_schema",
                "The library version is not supported.",
            ));
        }
        let corrupt = || {
            Error::new(
                "store_corrupt",
                "The local customization library is invalid.",
            )
        };
        if self.next_id == 0
            || self.profiles.len() > PROFILE_LIMIT
            || self.backups.len() > BACKUP_LIMIT
            || self.assets.len() > assets::ASSET_LIMIT
            || self
                .assets
                .iter()
                .map(|asset| asset.size)
                .try_fold(0usize, usize::checked_add)
                .is_none_or(|bytes| bytes > assets::LIBRARY_BYTES)
        {
            return Err(corrupt());
        }
        if preset(&self.active_id).is_none()
            && !self
                .profiles
                .iter()
                .any(|record| record.id == self.active_id)
        {
            return Err(corrupt());
        }
        let mut ids = BTreeSet::new();
        if self
            .assets
            .iter()
            .any(|asset| !asset.valid_record() || !ids.insert(asset.id.as_str()))
        {
            return Err(corrupt());
        }
        let mut numbers = BTreeSet::new();
        let mut names: BTreeSet<_> = PRESETS
            .iter()
            .map(|preset| preset.name.to_lowercase())
            .collect();
        for record in &mut self.profiles {
            let id = number_id(&record.id, "p-")
                .filter(|id| *id < self.next_id)
                .ok_or_else(corrupt)?;
            record.draft.validate().map_err(|_| corrupt())?;
            if !numbers.insert(id) || !names.insert(record.draft.name.to_lowercase()) {
                return Err(corrupt());
            }
            record
                .draft
                .validate_links(&self.assets)
                .map_err(|_| corrupt())?;
        }
        for backup in &mut self.backups {
            let id = number_id(&backup.id, "b-")
                .filter(|id| *id < self.next_id)
                .ok_or_else(corrupt)?;
            if !numbers.insert(id) {
                return Err(corrupt());
            }
            backup.draft.validate().map_err(|_| corrupt())?;
            backup
                .draft
                .validate_links(&self.assets)
                .map_err(|_| corrupt())?;
        }
        Ok(())
    }

    pub fn state(&self) -> State<'_> {
        let profiles = PRESETS
            .iter()
            .map(|preset| Summary {
                id: preset.id,
                name: preset.name,
                preset: true,
            })
            .chain(self.profiles.iter().map(|profile| Summary {
                id: &profile.id,
                name: &profile.draft.name,
                preset: false,
            }))
            .collect();
        State {
            active_id: &self.active_id,
            profiles,
            assets: &self.assets,
            backups: self.backups.iter().map(Backup::summary).collect(),
        }
    }

    fn index(&self, id: &str) -> Result<usize> {
        if preset(id).is_some() {
            return Err(Error::new(
                "preset_readonly",
                "Duplicate built-in presets to edit them.",
            ));
        }
        self.profiles
            .iter()
            .position(|p| p.id == id)
            .ok_or_else(|| Error::new("missing_profile", "The profile does not exist."))
    }

    pub fn profile(&self, id: &str) -> Result<Profile> {
        if let Some(preset) = preset(id) {
            return Ok(preset.profile());
        }
        self.index(id).map(|index| self.at(index))
    }

    fn at(&self, index: usize) -> Profile {
        let record = &self.profiles[index];
        Profile {
            id: record.id.clone(),
            preset: false,
            draft: record.draft.clone(),
        }
    }

    fn next(&mut self, prefix: &str) -> Result<String> {
        let id = format!("{prefix}-{}", self.next_id);
        self.next_id = self.next_id.checked_add(1).ok_or_else(Error::full)?;
        Ok(id)
    }

    fn occupied(&self, title: &str, except: Option<&str>) -> bool {
        let folded = title.to_lowercase();
        PRESETS.iter().any(|p| p.name.to_lowercase() == folded)
            || self
                .profiles
                .iter()
                .any(|p| except != Some(&p.id) && p.draft.name.to_lowercase() == folded)
    }

    fn available_title(&self, title: &str) -> String {
        if !self.occupied(title, None) {
            return title.to_owned();
        }
        for suffix in 2..=PROFILE_LIMIT + PRESETS.len() + 1 {
            let suffix = format!(" ({suffix})");
            let mut boundary = (crate::NAME_LIMIT - suffix.len()).min(title.len());
            while !title.is_char_boundary(boundary) {
                boundary -= 1;
            }
            let prefix = &title[..boundary];
            let name = prefix.trim_end().to_owned() + &suffix;
            if !self.occupied(&name, None) {
                return name;
            }
        }
        // At most PROFILE_LIMIT plus the four presets reserve names.
        unreachable!("a bounded library always has another available suffix")
    }

    pub fn insert(&mut self, mut draft: Draft, assign_name: bool) -> Result<Profile> {
        if self.profiles.len() >= PROFILE_LIMIT {
            return Err(Error::full());
        }
        draft.validate()?;
        draft.validate_links(&self.assets)?;
        if assign_name {
            draft.name = self.available_title(&draft.name);
        } else if self.occupied(&draft.name, None) {
            return Err(Error::new(
                "duplicate_name",
                "A profile already uses this name.",
            ));
        }
        let id = self.next("p")?;
        self.profiles.push(Record { id, draft });
        Ok(self.at(self.profiles.len() - 1))
    }

    pub fn update(&mut self, id: &str, mut draft: Draft) -> Result<Profile> {
        let index = self.index(id)?;
        draft.validate()?;
        draft.validate_links(&self.assets)?;
        if self.occupied(&draft.name, Some(id)) {
            return Err(Error::new(
                "duplicate_name",
                "A profile already uses this name.",
            ));
        }
        self.profiles[index].draft = draft;
        Ok(self.at(index))
    }

    pub fn rename(&mut self, id: &str, name: String) -> Result<Profile> {
        let index = self.index(id)?;
        let mut draft = self.profiles[index].draft.clone();
        draft.name = name;
        self.update(id, draft)
    }

    pub fn duplicate(&mut self, id: &str, name: String) -> Result<Profile> {
        let mut draft = self.profile(id)?.draft;
        draft.name = name;
        self.insert(draft, false)
    }

    pub fn activate(&mut self, id: &str) -> Result<Profile> {
        let profile = self.profile(id)?;
        self.active_id = profile.id.clone();
        Ok(profile)
    }

    pub fn delete(&mut self, id: &str) -> Result<()> {
        let index = self.index(id)?;
        self.profiles.remove(index);
        if self.active_id == id {
            self.active_id = DEFAULT_ID.into();
        }
        Ok(())
    }

    pub fn restore_defaults(&mut self, id: &str) -> Result<Profile> {
        let index = self.index(id)?;
        let existing = self.profiles[index].draft.clone();
        let defaults = Draft::for_preset(&existing.name, Appearance::default());
        if existing != defaults {
            self.record_backup(existing)?;
            self.profiles[index].draft = defaults;
        }
        Ok(self.at(index))
    }

    fn record_backup(&mut self, draft: Draft) -> Result<BackupSummary<'_>> {
        if self.backups.len() >= BACKUP_LIMIT {
            return Err(Error::full());
        }
        let id = self.next("b")?;
        let created_ms = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_millis()
            .try_into()
            .unwrap_or(u64::MAX);
        self.backups.insert(
            0,
            Backup {
                id,
                created_ms,
                draft,
            },
        );
        Ok(self.backups[0].summary())
    }

    pub fn backup(&mut self, id: &str) -> Result<BackupSummary<'_>> {
        let draft = self.profile(id)?.draft;
        self.record_backup(draft)
    }

    pub fn backup_draft(&self, id: &str) -> Result<Draft> {
        Ok(self.backups[self.backup_index(id)?].draft.clone())
    }

    pub fn delete_backup(&mut self, id: &str) -> Result<()> {
        let index = self.backup_index(id)?;
        self.backups.remove(index);
        Ok(())
    }

    fn backup_index(&self, id: &str) -> Result<usize> {
        self.backups
            .iter()
            .position(|item| item.id == id)
            .ok_or_else(|| Error::new("missing_backup", "The backup does not exist."))
    }

    pub fn remove_asset(&mut self, id: &str) -> Result<()> {
        if self
            .profiles
            .iter()
            .map(|p| &p.draft)
            .chain(self.backups.iter().map(|b| &b.draft))
            .any(|draft| draft.asset_ids.iter().any(|reference| reference == id))
        {
            return Err(Error::new(
                "asset_in_use",
                "A profile or backup references this resource.",
            ));
        }
        let index = self
            .assets
            .iter()
            .position(|asset| asset.id == id)
            .ok_or_else(|| Error::new("missing_asset", "The resource does not exist."))?;
        self.assets.remove(index);
        Ok(())
    }
}
