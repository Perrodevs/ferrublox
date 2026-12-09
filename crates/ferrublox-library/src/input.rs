//! Extracts only a public Place ID. URLs and their query/fragment are never stored.

pub(crate) const MAX_INPUT_BYTES: usize = 2_048;

pub(crate) fn parse(input: &str) -> Option<u64> {
    if input.len() > MAX_INPUT_BYTES {
        return None;
    }
    let input = input.trim();
    if input
        .chars()
        .any(|c| c.is_whitespace() || c.is_control() || c == '\\')
    {
        return None;
    }
    if let Some(id) = decimal(input) {
        return Some(id);
    }

    let (scheme, rest) = input.split_once("://")?;
    if !scheme.eq_ignore_ascii_case("https") {
        return None;
    }
    let (host, rest) = rest.split_once('/')?;
    if !host.eq_ignore_ascii_case("www.roblox.com") && !host.eq_ignore_ascii_case("roblox.com") {
        return None;
    }

    let path = rest.split(['?', '#']).next()?;
    let target = path.strip_prefix("games/")?;
    let mut segments = target.strip_suffix('/').unwrap_or(target).split('/');
    let id = decimal(segments.next()?)?;
    let slug = segments.next();
    if slug.is_some_and(|s| s.is_empty() || matches!(s, "." | "..")) || segments.next().is_some() {
        return None;
    }
    Some(id)
}

fn decimal(input: &str) -> Option<u64> {
    ferrublox_core::place_id::parse(input.as_bytes()).map(|value| value.get() as u64)
}
