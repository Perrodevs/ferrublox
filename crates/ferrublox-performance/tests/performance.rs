use ferrublox_performance::{MAX_POINTS, request};
use serde_json::{Value, json};

fn call(req: Value) -> Value {
    serde_json::from_str(&request(req.to_string().as_bytes())).unwrap()
}
fn data(req: Value) -> Value {
    let result = call(req);
    assert_eq!(result["ok"], true, "{result}");
    result["data"].clone()
}
fn raw(pid: i32, start: u64, clock: u64, cpu: u64) -> Value {
    json!({"pid":pid,"start_id":start,"monotonic_ns":clock,"cpu_ns":cpu,"rss_bytes":120,"private_bytes":null})
}
fn point(clock: u64, cpu: Option<f64>, memory: Option<u64>) -> Value {
    json!({"monotonic_ns":clock,"cpu_percent":cpu,"rss_bytes":memory})
}

#[test]
fn sample_normalizes_by_one_core_and_avoids_exposing_pid() {
    let first = raw(42, 1000, u64::MAX - 2_000_000_000, u64::MAX - 4_000_000_000);
    let second = raw(42, 1000, u64::MAX, u64::MAX - 1_000_000_000);
    let initial = data(json!({"op":"sample","current":first}));
    assert_eq!(initial["cpu_percent"], Value::Null);
    let measured = data(json!({"op":"sample","previous":first,"current":second}));
    assert_eq!(
        measured,
        json!({"monotonic_ns":u64::MAX,"cpu_percent":150.0,"rss_bytes":120,"private_bytes":null})
    );
}

#[test]
fn reused_pid_missing_counters_and_clock_discontinuities_skip_cpu() {
    let first = raw(42, 1, 1000, 200);
    for current in [
        raw(42, 2, 2000, 400),
        raw(43, 1, 2000, 400),
        raw(42, 1, 999, 400),
        raw(42, 1, 1000, 400),
        raw(42, 1, 2000, 199),
        json!({"pid":42,"start_id":1,"monotonic_ns":2000,"rss_bytes":120}),
    ] {
        let out = data(json!({"op":"sample","previous":first,"current":current}));
        assert_eq!(out["cpu_percent"], Value::Null);
        assert_eq!(out["rss_bytes"], 120);
    }
    let idle = data(json!({"op":"sample","previous":first,"current":raw(42,1,2000,200)}));
    assert_eq!(idle["cpu_percent"], 0.0);
    for invalid in [raw(0, 1, 1, 1), raw(10, 0, 1, 1)] {
        assert_eq!(
            call(json!({"op":"sample","current":invalid}))["error"]["code"],
            "invalid_request"
        );
    }
}

#[test]
fn session_summary_reports_counts_duration_and_observed_statistics() {
    let start = 120_000_000_000;
    let points = [
        point(start, None, Some(2)),
        point(start + 1_000_000_000, Some(60.0), Some(2)),
        point(start + 2_000_000_000, Some(0.0), Some(8)),
        point(start + 3_000_000_000, Some(90.0), Some(4)),
    ];
    let report = data(json!({"op":"summary","points":points}));
    assert_eq!(
        report,
        json!({"count":4,"duration_seconds":3.0,"cpu_percent":{"count":3,"mean":50.0,"median":60.0,"max":90.0},"rss_bytes":{"count":4,"mean":4.0,"median":3.0,"max":8.0},"private_bytes":null})
    );
    let empty = data(json!({"op":"summary","points":[]}));
    assert_eq!(empty["count"], 0);
    assert_eq!(empty["duration_seconds"], 0.0);
    assert_eq!(empty["cpu_percent"], Value::Null);
}

#[test]
fn comparisons_use_candidate_minus_baseline_and_keep_missing_values_unknown() {
    let base = [
        point(0, Some(0.0), Some(1024)),
        point(1_000_000_000, Some(0.0), Some(1024)),
    ];
    let trial = [
        point(9_000_000_000, Some(10.0), None),
        point(11_000_000_000, Some(30.0), Some(512)),
    ];
    let report = data(json!({"op":"compare","baseline":base,"candidate":trial}));
    assert_eq!(
        report["duration_seconds"],
        json!({"absolute":1.0,"percent":100.0})
    );
    assert_eq!(
        report["cpu_percent"]["mean"],
        json!({"absolute":20.0,"percent":null})
    );
    assert_eq!(
        report["cpu_percent"]["max"],
        json!({"absolute":30.0,"percent":null})
    );
    assert_eq!(
        report["rss_bytes"]["median"],
        json!({"absolute":-512.0,"percent":-50.0})
    );
    assert_eq!(report["private_bytes"], Value::Null);
    assert_eq!(
        call(json!({"op":"compare","baseline":[],"candidate":trial}))["error"]["code"],
        "invalid_request"
    );
}

#[test]
fn malformed_or_oversized_recordings_cannot_create_fabricated_metrics() {
    let sample = point(0, Some(10.0), None);
    for points in [
        vec![sample.clone(), sample.clone()],
        vec![point(2, None, None), sample.clone()],
        vec![point(0, Some(-1.0), None)],
    ] {
        assert_eq!(
            call(json!({"op":"summary","points":points}))["error"]["code"],
            "invalid_request"
        );
    }
    assert_eq!(
        call(json!({"op":"summary","points":vec![sample; MAX_POINTS+1]}))["error"]["code"],
        "too_large"
    );
    assert!(request(&vec![b' '; ferrublox_performance::REQUEST_LIMIT + 1]).contains("too_large"));
    assert!(request(b"broken input").contains("invalid_request"));
}
