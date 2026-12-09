use ferrublox_config::request;
use serde_json::{Value, json};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

fn call(input: Value) -> Value {
    serde_json::from_str(&request(input.to_string().as_bytes())).unwrap()
}
fn data(input: Value) -> Value {
    let response = call(input);
    assert_eq!(response["ok"], true, "{response}");
    response["data"].clone()
}
fn error(input: Value, code: &str) {
    let response = call(input);
    assert_eq!(response["error"]["code"], code, "{response}");
}

struct Fixture(PathBuf);
impl Fixture {
    fn new() -> Self {
        static ID: AtomicU64 = AtomicU64::new(0);
        loop {
            let path = std::env::temp_dir().join(format!(
                "ferrublox-engine-{}-{}",
                std::process::id(),
                ID.fetch_add(1, Ordering::Relaxed)
            ));
            match fs::create_dir(&path) {
                Ok(()) => return Self(path),
                Err(err) if err.kind() == std::io::ErrorKind::AlreadyExists => (),
                Err(err) => panic!("{err}"),
            }
        }
    }
    fn store(&self) -> PathBuf {
        self.0.join("dev.posho.FerruBlox/Config")
    }
}
impl Drop for Fixture {
    fn drop(&mut self) {
        fs::remove_dir_all(&self.0).unwrap();
    }
}
fn save(root: &Path, expected: &str, json: &str) -> Value {
    data(json!({"op":"save","store":root,"expected":expected,"json":json}))
}

#[test]
fn invalid_inputs_never_turn_into_an_empty_configuration() {
    for bad in [
        "{",
        "[]",
        "null",
        r#"{"a":1,"\u0061":2}"#,
        r#"{"a":[{"x":1,"x":2}]}"#,
        r#"{"a":[{"x":"\uD800"}]}"#,
        r#"{"a":[{"x":"\uDC00"}]}"#,
    ] {
        error(json!({"op":"parse","json":bad}), "invalid_json");
    }
    for bad in [
        r#"{"DFIntTextureQualityOverride":"3"}"#,
        r#"{"DFIntTextureQualityOverride":3.5}"#,
        r#"{"DFFlagTextureQualityOverrideEnabled":1}"#,
    ] {
        error(json!({"op":"parse","json":bad}), "invalid_type");
    }
    error(
        json!({"op":"parse","json":" ".repeat(1_048_577)}),
        "too_large",
    );
    let nested = format!("{{\"x\":{}true{}}}", "[".repeat(230), "]".repeat(230));
    error(json!({"op":"parse","json":nested}), "invalid_json");
}

#[test]
fn import_export_and_visual_edits_preserve_unknown_values_exactly() {
    let text = r#"{"unknown":{"$serde_json::private::Number":[null,123456789012345678901234567890,0.000000123456789e456]},"DFIntTextureQualityOverride":1}"#;
    for op in ["parse", "export"] {
        assert_eq!(data(json!({"op":op,"json":text}))["json"], text);
    }
    let changed =
        data(json!({"op":"edit","json":text,"key":"DFIntTextureQualityOverride","value":2}));
    let output = changed["json"].as_str().unwrap();
    assert!(output.contains(r#"{"$serde_json::private::Number":[null,123456789012345678901234567890,0.000000123456789e456]}"#));
    assert!(output.contains("\"DFIntTextureQualityOverride\": 2"));
    let removed = data(json!({"op":"edit","json":output,"key":"DFIntTextureQualityOverride"}));
    assert!(
        !removed["json"]
            .as_str()
            .unwrap()
            .contains("DFIntTextureQualityOverride")
    );
    for invalid in [Value::Null, json!([]), json!({})] {
        error(
            json!({"op":"edit","json":"{}","key":"unknown","value":invalid}),
            "invalid_type",
        );
    }
    error(
        json!({"op":"edit","json":"{}","key":"DFFlagTextureQualityOverrideEnabled","value":"true"}),
        "invalid_type",
    );
}

#[test]
fn diff_preserves_types_distinguishes_null_and_ignores_irrelevant_formatting() {
    let base = r#"{"remove":null,"change":"1","same":{"x":[100e-2,"a"],"y":true},"large":9007199254740992}"#;
    let next =
        r#"{"add":null,"change":1,"same":{"y":true,"x":[1.00,"\u0061"]},"large":9007199254740993}"#;
    let out = data(json!({"op":"compare","base":base,"json":next}));
    assert_eq!(
        out["changes"],
        json!([
            {"key":"add","kind":"added","after":null,"after_json":"null"},
            {"key":"change","kind":"changed","before":"1","after":1,"before_json":r#""1""#,"after_json":"1"},
            {"key":"large","kind":"changed","before":9007199254740992u64,"after":9007199254740993u64,"before_json":"9007199254740992","after_json":"9007199254740993"},
            {"key":"remove","kind":"removed","before":null,"before_json":"null"},
        ])
    );
    let huge = data(
        json!({"op":"compare","base":r#"{"n":10e-1000000000000000000000}"#,"json":r#"{"n":1e-999999999999999999999}"#}),
    );
    assert_eq!(huge["changes"], json!([]));
}

#[test]
fn prior_revisions_are_snapshotted_and_restores_are_reversible() {
    let fixture = Fixture::new();
    let root = fixture.store();
    let absent = data(json!({"op":"state","store":root}));
    assert_eq!(
        absent,
        json!({"exists":false,"revision":"missing","json":"{}","valid":true})
    );
    error(
        json!({"op":"backup","store":root,"expected":"missing"}),
        "missing_draft",
    );
    let first = save(&root, "missing", r#"{"a":1}"#);
    let second = save(&root, first["revision"].as_str().unwrap(), r#"{"a":2}"#);
    let items = data(json!({"op":"backups","store":root}));
    let backups = items["backups"].as_array().unwrap();
    assert_eq!(backups.len(), 1);
    assert_eq!(backups[0]["revision"], first["revision"]);
    let restored = data(
        json!({"op":"restore","store":root,"expected":second["revision"],"id":backups[0]["id"]}),
    );
    assert_eq!(restored, first);
    let manual = data(json!({"op":"backup","store":root,"expected":first["revision"]}));
    assert_eq!(manual["backups"].as_array().unwrap().len(), 3);
    assert!(
        manual["backups"]
            .as_array()
            .unwrap()
            .iter()
            .any(|v| v["revision"] == second["revision"])
    );
}

#[test]
fn external_reformatting_and_interrupted_staging_preserve_the_live_file() {
    let fixture = Fixture::new();
    let root = fixture.store();
    let first = save(&root, "missing", "{}");
    fs::write(root.join(".pending-abandoned"), "{partial").unwrap();
    assert_eq!(data(json!({"op":"state","store":root})), first);
    fs::write(root.join("draft.json"), "{ }").unwrap();
    error(
        json!({"op":"save","store":root,"expected":first["revision"],"json":r#"{"new":true}"#}),
        "external_change",
    );
    assert_eq!(fs::read_to_string(root.join("draft.json")).unwrap(), "{ }");
}

#[test]
fn noncooperating_writer_and_corrupt_or_removed_backup_do_not_overwrite_draft() {
    let fixture = Fixture::new();
    let root = fixture.store();
    let first = save(&root, "missing", r#"{"a":1}"#);
    let second = save(&root, first["revision"].as_str().unwrap(), r#"{"a":2}"#);
    let items = data(json!({"op":"backups","store":root}));
    let id = items["backups"][0]["id"].as_str().unwrap();
    let path = root.join("backups").join(format!("{id}.json"));
    let restore = json!({"op":"restore","id":id,"expected":second["revision"],"store":root});
    fs::write(&path, "{}").unwrap();
    error(restore.clone(), "backup_corrupt");
    fs::remove_file(path).unwrap();
    error(restore, "backup_missing");
    assert_eq!(data(json!({"op":"state","store":root})), second);
}

#[test]
fn rejects_unsafe_roots_and_traversal_ids() {
    let fixture = Fixture::new();
    let protected = fixture.0.join("COM.ROBLOX.RobloxPlayer");
    fs::create_dir(&protected).unwrap();
    for root in [
        protected.join("dev.posho.FerruBlox/Config"),
        fixture.0.join("other/Config"),
        fixture.0.join("sandbox/../dev.posho.FerruBlox/Config"),
    ] {
        error(json!({"op":"state","store":root}), "unsafe_path");
    }
    for id in ["../../settings".into(), "-".repeat(4096)] {
        error(
            json!({"op":"restore","store":fixture.store(),"expected":"missing","id":id}),
            "unsafe_path",
        );
    }
}

#[cfg(unix)]
#[test]
fn rejects_symlinks_and_fails_closed_when_backup_storage_is_unavailable() {
    use std::os::unix::fs::symlink;
    let fixture = Fixture::new();
    let root = fixture.store();
    let first = save(&root, "missing", "{}");
    let protected = fixture.0.join("outside");
    fs::write(&protected, "untouched").unwrap();
    symlink(&protected, root.join("backups")).unwrap();
    error(
        json!({"op":"save","store":root,"expected":first["revision"],"json":"{ }"}),
        "unsafe_path",
    );
    assert_eq!(fs::read_to_string(root.join("draft.json")).unwrap(), "{}");
    fs::remove_file(root.join("draft.json")).unwrap();
    symlink(&protected, root.join("draft.json")).unwrap();
    error(json!({"op":"state","store":root}), "unsafe_path");
    assert_eq!(fs::read_to_string(protected).unwrap(), "untouched");
}

#[cfg(unix)]
#[test]
fn existing_writable_store_directories_fail_closed() {
    use std::os::unix::fs::PermissionsExt;

    let fixture = Fixture::new();
    let root = fixture.store();
    let original = save(&root, "missing", "{}");
    let backup_dir = root.join("backups");
    fs::create_dir(&backup_dir).unwrap();
    for path in [root.parent().unwrap(), root.as_path(), &backup_dir] {
        fs::set_permissions(path, fs::Permissions::from_mode(0o770)).unwrap();
        error(
            json!({"op":"save","store":root,"expected":original["revision"],"json":"{ }"}),
            "unsafe_path",
        );
        assert_eq!(fs::read_to_string(root.join("draft.json")).unwrap(), "{}");
        fs::set_permissions(path, fs::Permissions::from_mode(0o700)).unwrap();
    }
    assert_eq!(data(json!({"op":"state","store":root})), original);
}

#[test]
fn store_lock_prevents_two_writers_and_releases_on_close() {
    let fixture = Fixture::new();
    let root = fixture.store();
    data(json!({"op":"state","store":root}));
    let lock = std::fs::File::options()
        .read(true)
        .write(true)
        .open(root.join(".lock"))
        .unwrap();
    lock.lock().unwrap();
    error(
        json!({"op":"save","store":root,"expected":"missing","json":"{}"}),
        "busy",
    );
    drop(lock);
    assert!(save(&root, "missing", "{}")["exists"].as_bool().unwrap());
}

#[cfg(unix)]
#[test]
fn denied_write_leaves_the_previous_draft_available() {
    use std::os::unix::fs::PermissionsExt;
    let fixture = Fixture::new();
    let root = fixture.store();
    let state = save(&root, "missing", "{}");
    fs::set_permissions(&root, fs::Permissions::from_mode(0o500)).unwrap();
    // Root may bypass filesystem permissions (e.g. privileged CI containers).
    if fs::write(root.join("probe"), "").is_err() {
        error(
            json!({"op":"save","store":root,"expected":state["revision"],"json":"{ }"}),
            "permission_denied",
        );
        assert_eq!(fs::read_to_string(root.join("draft.json")).unwrap(), "{}");
    }
    fs::set_permissions(root, fs::Permissions::from_mode(0o700)).unwrap();
}

#[test]
fn malformed_external_draft_can_be_repaired_with_exact_revision_and_raw_checkpoint() {
    let fixture = Fixture::new();
    let root = fixture.store();
    let state = save(&root, "missing", r#"{"a":1}"#);
    let items = data(json!({"op":"backup","store":root,"expected":state["revision"]}));
    let id = &items["backups"][0]["id"];
    let broken = r#"{"a":"#;
    fs::write(root.join("draft.json"), broken).unwrap();
    error(
        json!({"op":"restore","store":root,"expected":state["revision"],"id":id}),
        "external_change",
    );
    let damaged = data(json!({"op":"state","store":root}));
    assert_eq!(damaged["valid"], false);
    assert_eq!(damaged["json"], broken);
    let repaired =
        data(json!({"op":"restore","store":root,"expected":damaged["revision"],"id":id}));
    assert_eq!(repaired, state);
    let items = data(json!({"op":"backups","store":root}));
    let raw = items["backups"]
        .as_array()
        .unwrap()
        .iter()
        .find(|v| v["revision"] == damaged["revision"])
        .unwrap();
    assert_eq!(
        fs::read_to_string(
            root.join("backups")
                .join(format!("{}.json", raw["id"].as_str().unwrap()))
        )
        .unwrap(),
        broken
    );
    error(
        json!({"op":"restore","store":root,"expected":repaired["revision"],"id":raw["id"]}),
        "backup_corrupt",
    );
}
