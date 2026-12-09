//! Portable process counter deltas and descriptive session statistics.
#![forbid(unsafe_code)]

use serde::{Deserialize, Serialize};

pub const REQUEST_LIMIT: usize = 4 * 1024 * 1024;
pub const MAX_POINTS: usize = 10_000;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Raw {
    pid: i32,
    start_id: u64,
    monotonic_ns: u64,
    cpu_ns: Option<u64>,
    rss_bytes: Option<u64>,
    private_bytes: Option<u64>,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Point {
    monotonic_ns: u64,
    cpu_percent: Option<f64>,
    rss_bytes: Option<u64>,
    private_bytes: Option<u64>,
}

#[derive(Serialize)]
struct Stats {
    count: usize,
    mean: f64,
    median: f64,
    max: f64,
}

#[derive(Serialize)]
struct Summary {
    duration_seconds: f64,
    count: usize,
    cpu_percent: Option<Stats>,
    rss_bytes: Option<Stats>,
    private_bytes: Option<Stats>,
}

#[derive(Serialize)]
struct Delta {
    absolute: f64,
    percent: Option<f64>,
}

#[derive(Serialize)]
struct StatDeltas {
    mean: Delta,
    median: Delta,
    max: Delta,
}

#[derive(Serialize)]
struct Comparison {
    duration_seconds: Delta,
    cpu_percent: Option<StatDeltas>,
    rss_bytes: Option<StatDeltas>,
    private_bytes: Option<StatDeltas>,
}

#[derive(Debug, Serialize)]
struct Error {
    code: &'static str,
    message: &'static str,
}

type Result<T> = std::result::Result<T, Error>;

fn invalid(message: &'static str) -> Error {
    Error {
        code: "invalid_request",
        message,
    }
}

fn cpu_delta(previous: &Raw, current: &Raw) -> Option<f64> {
    if previous.pid != current.pid || previous.start_id != current.start_id {
        return None;
    }
    let elapsed = current.monotonic_ns.checked_sub(previous.monotonic_ns)?;
    let cpu = current.cpu_ns?.checked_sub(previous.cpu_ns?)?;
    (elapsed != 0).then(|| 100.0 * cpu as f64 / elapsed as f64)
}

fn sample(previous: Option<Raw>, current: Raw) -> Result<Point> {
    if current.pid <= 0
        || current.start_id == 0
        || previous
            .as_ref()
            .is_some_and(|p| p.pid <= 0 || p.start_id == 0)
    {
        return Err(invalid("Missing process incarnation."));
    }
    Ok(Point {
        monotonic_ns: current.monotonic_ns,
        cpu_percent: previous.as_ref().and_then(|prev| cpu_delta(prev, &current)),
        rss_bytes: current.rss_bytes,
        private_bytes: current.private_bytes,
    })
}

fn stats(values: impl Iterator<Item = f64>) -> Option<Stats> {
    let mut sorted: Vec<_> = values.collect();
    if sorted.is_empty() {
        return None;
    }
    sorted.sort_unstable_by(f64::total_cmp);
    let count = sorted.len();
    let middle = count / 2;
    let median = if count % 2 == 0 {
        (sorted[middle - 1] + sorted[middle]) * 0.5
    } else {
        sorted[middle]
    };
    Some(Stats {
        count,
        mean: sorted.iter().sum::<f64>() / count as f64,
        median,
        max: sorted[count - 1],
    })
}

fn summary(points: &[Point]) -> Result<Summary> {
    if points.len() > MAX_POINTS {
        return Err(Error {
            code: "too_large",
            message: "Maximum 10000 points per series.",
        });
    }
    if points
        .windows(2)
        .any(|pair| pair[1].monotonic_ns <= pair[0].monotonic_ns)
    {
        return Err(invalid(
            "Samples must be in strictly increasing monotonic time.",
        ));
    }
    // A delta is formed from two unsigned 64-bit counters with >=1 ns elapsed.
    let max_cpu = 100.0 * u64::MAX as f64;
    if points
        .iter()
        .filter_map(|p| p.cpu_percent)
        .any(|v| !v.is_finite() || !(0.0..=max_cpu).contains(&v))
    {
        return Err(invalid("Invalid CPU percentage."));
    }
    let elapsed = points
        .first()
        .zip(points.last())
        .map_or(0, |(first, last)| last.monotonic_ns - first.monotonic_ns);
    Ok(Summary {
        count: points.len(),
        duration_seconds: elapsed as f64 / 1e9,
        cpu_percent: stats(points.iter().filter_map(|p| p.cpu_percent)),
        rss_bytes: stats(points.iter().filter_map(|p| p.rss_bytes.map(|v| v as f64))),
        private_bytes: stats(
            points
                .iter()
                .filter_map(|p| p.private_bytes.map(|v| v as f64)),
        ),
    })
}

fn delta(baseline: f64, candidate: f64) -> Delta {
    let absolute = candidate - baseline;
    let percent = (baseline != 0.0)
        .then(|| 100.0 * absolute / baseline)
        .filter(|v| v.is_finite());
    Delta { absolute, percent }
}

fn compare_stats(baseline: Option<Stats>, candidate: Option<Stats>) -> Option<StatDeltas> {
    let (a, b) = (baseline?, candidate?);
    Some(StatDeltas {
        mean: delta(a.mean, b.mean),
        median: delta(a.median, b.median),
        max: delta(a.max, b.max),
    })
}

fn compare(baseline: &[Point], candidate: &[Point]) -> Result<Comparison> {
    if baseline.is_empty() || candidate.is_empty() {
        return Err(invalid("A comparison requires a sample from each session."));
    }
    let a = summary(baseline)?;
    let b = summary(candidate)?;
    Ok(Comparison {
        duration_seconds: delta(a.duration_seconds, b.duration_seconds),
        cpu_percent: compare_stats(a.cpu_percent, b.cpu_percent),
        rss_bytes: compare_stats(a.rss_bytes, b.rss_bytes),
        private_bytes: compare_stats(a.private_bytes, b.private_bytes),
    })
}

// Decode the operation separately so serde_json reads native f64 fields directly.
// An internally tagged serde enum buffers numbers before their type is known.
#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
enum Operation {
    Sample,
    Summary,
    Compare,
}

#[derive(Deserialize)]
struct Header {
    op: Operation,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct SampleRequest {
    #[serde(rename = "op")]
    _op: Operation,
    previous: Option<Raw>,
    current: Raw,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct SummaryRequest {
    #[serde(rename = "op")]
    _op: Operation,
    points: Vec<Point>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct CompareRequest {
    #[serde(rename = "op")]
    _op: Operation,
    baseline: Vec<Point>,
    candidate: Vec<Point>,
}

fn decode<'a, T: Deserialize<'a>>(bytes: &'a [u8]) -> Result<T> {
    serde_json::from_slice(bytes).map_err(|_| invalid("Invalid performance request."))
}

#[derive(Serialize)]
struct Success<T> {
    ok: bool,
    data: T,
}
#[derive(Serialize)]
struct Failure {
    ok: bool,
    error: Error,
}

fn success<T: Serialize>(data: T) -> String {
    serde_json::to_string(&Success { ok: true, data }).expect("finite numeric report")
}

fn dispatch(bytes: &[u8]) -> Result<String> {
    if bytes.len() > REQUEST_LIMIT {
        return Err(Error {
            code: "too_large",
            message: "Performance request exceeds 4 MiB.",
        });
    }
    match decode::<Header>(bytes)?.op {
        Operation::Sample => {
            let req: SampleRequest = decode(bytes)?;
            Ok(success(sample(req.previous, req.current)?))
        }
        Operation::Summary => {
            let req: SummaryRequest = decode(bytes)?;
            Ok(success(summary(&req.points)?))
        }
        Operation::Compare => {
            let req: CompareRequest = decode(bytes)?;
            Ok(success(compare(&req.baseline, &req.candidate)?))
        }
    }
}

pub fn request(bytes: &[u8]) -> String {
    dispatch(bytes).unwrap_or_else(|error| {
        serde_json::to_string(&Failure { ok: false, error }).expect("static error report")
    })
}
