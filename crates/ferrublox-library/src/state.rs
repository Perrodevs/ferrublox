use crate::{Command, Error, Result};
use serde::{Deserialize, Serialize};
use std::{
    collections::BTreeSet,
    time::{SystemTime, UNIX_EPOCH},
};

const SCHEMA: u32 = 1;
const FAVORITE_LIMIT: usize = 200;
const COLLECTION_LIMIT: usize = 24;
const HISTORY_LIMIT: usize = 100;
const NAME_LIMIT: usize = 120;
const DATE_LIMIT: u64 = 253_402_300_799_999;
const DURATION_LIMIT: u64 = 604_800_000;

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Favorite {
    place_id: u64,
    added_ms: u64,
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Collection {
    id: String,
    name: String,
    place_ids: Vec<u64>,
}

#[derive(Clone, Copy, Deserialize, Serialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
enum Outcome {
    Started,
    Reused,
    Experience,
    Cancelled,
    Failure,
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct History {
    id: String,
    place_id: Option<u64>,
    date_ms: u64,
    outcome: Outcome,
    player_verified: bool,
    version: Option<String>,
    duration_ms: Option<u64>,
    performance_id: Option<String>,
}

impl History {
    fn valid(&self) -> bool {
        let verified = matches!(
            self.outcome,
            Outcome::Started | Outcome::Reused | Outcome::Experience
        );
        uuid(&self.id)
            && self.place_id.is_none_or(valid_place)
            && (self.outcome != Outcome::Experience || self.place_id.is_some())
            && valid_date(self.date_ms)
            && self.player_verified == verified
            && self.version.as_deref().is_none_or(valid_version)
            && self.duration_ms.is_none_or(valid_duration)
            && self.performance_id.as_deref().is_none_or(uuid)
            && (verified
                || self.version.is_none()
                    && self.duration_ms.is_none()
                    && self.performance_id.is_none())
    }

    fn same_request(&self, other: &Self) -> bool {
        self.place_id == other.place_id
            && self.date_ms == other.date_ms
            && self.outcome == other.outcome
            && self.player_verified == other.player_verified
            && self.version == other.version
    }
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct Library {
    schema: u32,
    next_collection: u64,
    favorites: Vec<Favorite>,
    collections: Vec<Collection>,
    history_enabled: bool,
    history: Vec<History>,
}

impl Default for Library {
    fn default() -> Self {
        Self {
            schema: SCHEMA,
            next_collection: 1,
            favorites: Vec::new(),
            collections: Vec::new(),
            history_enabled: false,
            history: Vec::new(),
        }
    }
}

#[derive(Serialize)]
pub(crate) struct View<'a> {
    favorites: &'a [Favorite],
    collections: &'a [Collection],
    history_enabled: bool,
    history: &'a [History],
}

impl Library {
    pub(crate) fn view(&self) -> View<'_> {
        View {
            favorites: &self.favorites,
            collections: &self.collections,
            history_enabled: self.history_enabled,
            history: &self.history,
        }
    }

    pub(crate) fn is_valid(&self) -> bool {
        if self.schema != SCHEMA
            || self.next_collection == 0
            || self.favorites.len() > FAVORITE_LIMIT
            || self.collections.len() > COLLECTION_LIMIT
            || self.history.len() > HISTORY_LIMIT
        {
            return false;
        }
        let mut places = BTreeSet::new();
        let mut collection_ids = BTreeSet::new();
        let mut names = BTreeSet::new();
        let mut history_ids = BTreeSet::new();
        let mut performance_ids = BTreeSet::new();
        self.favorites.iter().all(|item| {
            valid_place(item.place_id) && valid_date(item.added_ms) && places.insert(item.place_id)
        }) && self.collections.iter().all(|group| {
            collection_number(&group.id).is_some_and(|n| n < self.next_collection)
                && collection_ids.insert(&group.id)
                && validated_name(&group.name).is_ok_and(|trimmed| trimmed == group.name)
                && names.insert(group.name.to_lowercase())
                && group.place_ids.len() <= FAVORITE_LIMIT
                && has_unique_place_ids(&group.place_ids, &places)
        }) && self.history.iter().all(|item| {
            item.valid()
                && history_ids.insert(item.id.to_ascii_lowercase())
                && item
                    .performance_id
                    .as_ref()
                    .is_none_or(|id| performance_ids.insert(id.to_ascii_lowercase()))
        })
    }

    pub(crate) fn apply(&mut self, command: Command) -> Result<bool> {
        match command {
            Command::Parse { .. } => Err(Error::invalid_request()),
            Command::State {} => Ok(false),
            Command::Favorite { place_id, enabled } => self.favorite(place_id, enabled),
            Command::CreateCollection { name } => self.create_collection(&name),
            Command::RenameCollection { id, name } => self.rename_collection(&id, &name),
            Command::RemoveCollection { id } => {
                let index = self.collection_index(&id)?;
                self.collections.remove(index);
                Ok(true)
            }
            Command::CollectionMember {
                id,
                place_id,
                enabled,
            } => self.collection_member(&id, place_id, enabled),
            Command::SetHistory { enabled } => {
                let changed = self.history_enabled != enabled;
                self.history_enabled = enabled;
                Ok(changed)
            }
            Command::Record { entry } => self.record(entry),
            Command::RemoveHistory { id } => {
                if !uuid(&id) {
                    return Err(invalid_history());
                }
                let old = self.history.len();
                self.history
                    .retain(|item| !item.id.eq_ignore_ascii_case(&id));
                Ok(self.history.len() != old)
            }
            Command::ClearHistory {} => {
                let changed = !self.history.is_empty();
                self.history.clear();
                Ok(changed)
            }
            Command::AssociatePerformance {
                id,
                performance_id,
                duration_ms,
            } => self.associate_performance(&id, &performance_id, duration_ms),
            Command::DisassociatePerformance { performance_id } => {
                self.disassociate_performance(&performance_id)
            }
        }
    }

    fn favorite(&mut self, place_id: u64, enabled: bool) -> Result<bool> {
        if !valid_place(place_id) {
            return Err(Error::new("invalid_place", "The Place ID is invalid."));
        }
        let present = self
            .favorites
            .iter()
            .position(|item| item.place_id == place_id);
        match (present, enabled) {
            (None, true) => {
                if self.favorites.len() == FAVORITE_LIMIT {
                    return Err(full());
                }
                self.favorites.push(Favorite {
                    place_id,
                    added_ms: now_ms(),
                });
            }
            (Some(index), false) => {
                self.favorites.remove(index);
                for group in &mut self.collections {
                    group.place_ids.retain(|id| *id != place_id);
                }
            }
            _ => return Ok(false),
        }
        Ok(true)
    }

    fn create_collection(&mut self, name: &str) -> Result<bool> {
        let name = validated_name(name)?;
        if self.collections.len() == COLLECTION_LIMIT {
            return Err(full());
        }
        self.check_name(name, None)?;
        let id = format!("c{}", self.next_collection);
        self.next_collection = self.next_collection.checked_add(1).ok_or_else(full)?;
        self.collections.push(Collection {
            id,
            name: name.into(),
            place_ids: Vec::new(),
        });
        Ok(true)
    }

    fn rename_collection(&mut self, id: &str, name: &str) -> Result<bool> {
        let name = validated_name(name)?;
        let index = self.collection_index(id)?;
        if self.collections[index].name == name {
            return Ok(false);
        }
        self.check_name(name, Some(index))?;
        self.collections[index].name = name.into();
        Ok(true)
    }

    fn check_name(&self, name: &str, except: Option<usize>) -> Result<()> {
        let key = name.to_lowercase();
        if self
            .collections
            .iter()
            .enumerate()
            .any(|(index, group)| Some(index) != except && group.name.to_lowercase() == key)
        {
            return Err(Error::new(
                "duplicate_name",
                "A collection already uses this name.",
            ));
        }
        Ok(())
    }

    fn collection_index(&self, id: &str) -> Result<usize> {
        self.collections
            .iter()
            .position(|item| item.id == id)
            .ok_or_else(|| Error::new("missing_collection", "The collection no longer exists."))
    }

    fn collection_member(&mut self, id: &str, place_id: u64, enabled: bool) -> Result<bool> {
        if !valid_place(place_id) {
            return Err(Error::new("invalid_place", "The Place ID is invalid."));
        }
        if enabled && !self.favorites.iter().any(|item| item.place_id == place_id) {
            return Err(Error::new(
                "missing_favorite",
                "Add the experience to favorites first.",
            ));
        }
        let index = self.collection_index(id)?;
        let members = &mut self.collections[index].place_ids;
        match (members.iter().position(|item| *item == place_id), enabled) {
            (None, true) => members.push(place_id),
            (Some(index), false) => {
                members.remove(index);
            }
            _ => return Ok(false),
        }
        Ok(true)
    }

    fn record(&mut self, entry: History) -> Result<bool> {
        if !entry.valid() {
            return Err(invalid_history());
        }
        if !self.history_enabled {
            return Ok(false);
        }
        if let Some(old) = self
            .history
            .iter()
            .find(|item| item.id.eq_ignore_ascii_case(&entry.id))
        {
            return if old.same_request(&entry) {
                Ok(false)
            } else {
                Err(Error::new(
                    "history_conflict",
                    "The launch record already exists.",
                ))
            };
        }
        if entry
            .performance_id
            .as_deref()
            .is_some_and(|id| self.performance_in_use(id, None))
        {
            return Err(performance_conflict());
        }
        self.history.push(entry);
        self.history
            .sort_by(|a, b| (b.date_ms, &b.id).cmp(&(a.date_ms, &a.id)));
        self.history.truncate(HISTORY_LIMIT);
        Ok(true)
    }

    fn associate_performance(
        &mut self,
        id: &str,
        performance_id: &str,
        duration_ms: Option<u64>,
    ) -> Result<bool> {
        if !uuid(id) || !uuid(performance_id) || !duration_ms.is_none_or(valid_duration) {
            return Err(invalid_history());
        }
        if !self.history_enabled {
            return Ok(false);
        }
        let index = self
            .history
            .iter()
            .position(|item| item.id.eq_ignore_ascii_case(id))
            .ok_or_else(|| Error::new("missing_history", "The launch record no longer exists."))?;
        if !self.history[index].player_verified {
            return Err(Error::new(
                "unverified_player",
                "A performance link requires a verified player process.",
            ));
        }
        if self.performance_in_use(performance_id, Some(index)) {
            return Err(performance_conflict());
        }
        let entry = &mut self.history[index];
        if entry
            .performance_id
            .as_deref()
            .is_some_and(|old| old.eq_ignore_ascii_case(performance_id))
            && entry.duration_ms == duration_ms
        {
            return Ok(false);
        }
        entry.performance_id = Some(performance_id.into());
        entry.duration_ms = duration_ms;
        Ok(true)
    }

    fn performance_in_use(&self, id: &str, except: Option<usize>) -> bool {
        self.history.iter().enumerate().any(|(index, entry)| {
            Some(index) != except
                && entry
                    .performance_id
                    .as_deref()
                    .is_some_and(|link| link.eq_ignore_ascii_case(id))
        })
    }

    fn disassociate_performance(&mut self, performance_id: &str) -> Result<bool> {
        if !uuid(performance_id) {
            return Err(invalid_history());
        }
        let Some(entry) = self.history.iter_mut().find(|item| {
            item.performance_id
                .as_deref()
                .is_some_and(|link| link.eq_ignore_ascii_case(performance_id))
        }) else {
            return Ok(false);
        };
        entry.performance_id = None;
        entry.duration_ms = None;
        Ok(true)
    }
}

fn now_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(1, |elapsed| {
            elapsed.as_millis().clamp(1, DATE_LIMIT.into()) as u64
        })
}

fn validated_name(name: &str) -> Result<&str> {
    let name = name.trim();
    if name.is_empty() || name.len() > NAME_LIMIT || name.chars().any(char::is_control) {
        return Err(Error::new(
            "invalid_name",
            "Enter a display name of up to 120 UTF-8 bytes.",
        ));
    }
    Ok(name)
}

fn collection_number(id: &str) -> Option<u64> {
    let text = id.strip_prefix('c')?;
    if text.starts_with('0') || !text.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    text.parse().ok()
}

fn has_unique_place_ids(ids: &[u64], favorites: &BTreeSet<u64>) -> bool {
    let mut seen = BTreeSet::new();
    ids.iter()
        .all(|id| favorites.contains(id) && seen.insert(id))
}

fn uuid(id: &str) -> bool {
    id.len() == 36
        && id.bytes().enumerate().all(|(index, byte)| {
            if matches!(index, 8 | 13 | 18 | 23) {
                byte == b'-'
            } else {
                byte.is_ascii_hexdigit()
            }
        })
}

fn valid_version(version: &str) -> bool {
    !version.is_empty()
        && version.len() <= 48
        && version
            .split('.')
            .all(|part| !part.is_empty() && part.bytes().all(|b| b.is_ascii_digit()))
}

fn valid_place(id: u64) -> bool {
    (1..=i64::MAX as u64).contains(&id)
}

fn valid_date(ms: u64) -> bool {
    (1..=DATE_LIMIT).contains(&ms)
}

fn valid_duration(ms: u64) -> bool {
    ms <= DURATION_LIMIT
}

fn full() -> Error {
    Error::new(
        "store_full",
        "The experience library has reached its capacity.",
    )
}

fn invalid_history() -> Error {
    Error::new("invalid_history", "The launch evidence is invalid.")
}

fn performance_conflict() -> Error {
    Error::new(
        "performance_conflict",
        "The performance session already has a launch record.",
    )
}
