use ferrublox_customization::request;
use serde_json::{Value, json};
use std::{
    fs,
    path::PathBuf,
    sync::atomic::{AtomicUsize, Ordering},
};

const PNG: &str = "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c63f83f33f13f00078d02f94efa55020000000049454e44ae426082";

static NEXT_TEST_ID: AtomicUsize = AtomicUsize::new(0);

struct Fixture {
    home: PathBuf,
    root: PathBuf,
}

impl Fixture {
    fn new() -> Self {
        let home = std::env::temp_dir().join(format!(
            "ferrublox-custom-test-{}-{}",
            std::process::id(),
            NEXT_TEST_ID.fetch_add(1, Ordering::Relaxed)
        ));
        fs::create_dir(&home).unwrap();
        let root = home.join("dev.posho.FerruBlox/Customization");
        Self { home, root }
    }

    fn call(&self, mut input: Value) -> Value {
        input["root"] = json!(self.root);
        reply(&input)
    }

    fn ok(&self, input: Value) -> Value {
        let answer = self.call(input);
        assert_eq!(answer["ok"], true, "{answer}");
        answer["value"].clone()
    }

    fn error(&self, input: Value, code: &str) {
        let answer = self.call(input);
        assert_eq!(answer["ok"], false, "{answer}");
        assert_eq!(answer["error"]["code"], code, "{answer}");
    }

    fn import_cursor(&self) -> Value {
        self.ok(json!({"op":"import_asset","kind":"cursor","name":"Mi cursor.png","bytes_hex":PNG}))
    }
}

impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.home);
    }
}

fn reply(input: &Value) -> Value {
    serde_json::from_str(&request(&serde_json::to_vec(input).unwrap())).unwrap()
}

fn appearance() -> Value {
    json!({"theme":"dark","accent":"teal","density":"compact","reduce_motion":true,"bootstrapper":"retro"})
}

fn fixture_draft() -> &'static str {
    "{\n  \"customValue\": {\"exact\": 9007199254740993, \"accent\": \"á\"}\n}"
}

fn create(title: &str, ids: Vec<&Value>) -> Value {
    json!({"op":"create","name":title,"appearance":appearance(),"notes":"Sólo comparación",
        "fastflags_json":fixture_draft(),"asset_ids":ids})
}

#[test]
fn defaults_and_selection_survive_reopens_without_touching_fastflags() {
    let fixture = Fixture::new();
    let state = fixture.ok(json!({"op":"state"}));
    assert_eq!(state["active_id"], "default");
    assert_eq!(state["assets"], json!([]));
    assert_eq!(
        state["profiles"],
        json!([
            {"id":"default","name":"Default","preset":true},
            {"id":"classic","name":"Classic","preset":true},
            {"id":"midnight","name":"Midnight","preset":true},
            {"id":"minimal","name":"Minimal","preset":true}
        ])
    );
    for (preset, style) in [
        ("default", "fluent"),
        ("classic", "classic"),
        ("midnight", "midnight"),
        ("minimal", "minimal"),
    ] {
        let profile = fixture.ok(json!({"op":"profile","id":preset}));
        assert_eq!(profile["appearance"]["bootstrapper"], style);
        assert_eq!(profile["fastflags_json"], Value::Null);
    }
    fixture.error(
        json!({"op":"rename","id":"classic","name":"Editado"}),
        "preset_readonly",
    );
    fixture.error(json!({"op":"delete","id":"classic"}), "preset_readonly");
    let profile = fixture.ok(create("Personal", Vec::new()));
    assert_eq!(profile["fastflags_json"], fixture_draft());
    assert_eq!(profile["appearance"], appearance());
    assert_eq!(
        fixture.ok(json!({"op":"activate","id":profile["id"]})),
        profile
    );
    assert_eq!(
        fixture.ok(json!({"op":"state"}))["active_id"],
        profile["id"]
    );
    assert!(!fixture.root.parent().unwrap().join("Config").exists());
    assert_eq!(
        fixture.ok(json!({"op":"delete","id":profile["id"]}))["active_id"],
        "default"
    );
}

#[test]
fn profiles_can_duplicate_rename_update_back_up_restore_and_reset() {
    let fixture = Fixture::new();
    let original = fixture.ok(create("Escena", Vec::new()));
    let id = &original["id"];
    let copy = fixture.ok(json!({"op":"duplicate","id":id,"name":"Escena alternativa"}));
    assert_ne!(copy["id"], *id);
    assert_eq!(copy["fastflags_json"], fixture_draft());
    fixture.error(
        json!({"op":"rename","id":copy["id"],"name":"ESCENA"}),
        "duplicate_name",
    );
    let renamed = fixture.ok(json!({"op":"rename","id":id,"name":"Escena nueva"}));
    assert_eq!(renamed["name"], "Escena nueva");
    let backup = fixture.ok(json!({"op":"backup","id":id}));
    assert_eq!(backup["name"], renamed["name"]);
    let updated = fixture.ok(json!({"op":"update","id":id,"name":renamed["name"],"appearance":appearance(),"notes":"Después"}));
    assert_eq!(updated["fastflags_json"], Value::Null);
    assert_eq!(updated["notes"], "Después");
    let restored = fixture.ok(json!({"op":"restore_backup","id":backup["id"]}));
    assert_ne!(restored["id"], *id);
    assert_eq!(restored["fastflags_json"], fixture_draft());
    assert_eq!(restored["notes"], original["notes"]);
    assert_eq!(fixture.ok(json!({"op":"profile","id":id})), updated);
    let reset = fixture.ok(json!({"op":"restore_defaults","id":id}));
    assert_eq!(reset["id"], *id);
    assert_eq!(reset["name"], renamed["name"]);
    assert_eq!(reset["appearance"]["theme"], "system");
    assert_eq!(reset["appearance"]["bootstrapper"], "fluent");
    assert_eq!(reset["notes"], "");
    assert_eq!(
        fixture.ok(json!({"op":"state"}))["backups"]
            .as_array()
            .unwrap()
            .len(),
        2
    );
    fixture.ok(json!({"op":"activate","id":copy["id"]}));
    assert_eq!(fixture.ok(json!({"op":"reset_active"}))["id"], "default");
    fixture.ok(json!({"op":"delete_backup","id":backup["id"]}));
    fixture.error(
        json!({"op":"restore_backup","id":backup["id"]}),
        "missing_backup",
    );
}

#[test]
fn portable_roundtrip_rehydrates_assets_and_preserves_flags_exactly() {
    let sender = Fixture::new();
    let asset = sender.import_cursor();
    let profile = sender.ok(create("Con cursor", vec![&asset["id"]]));
    let exported = sender.ok(json!({"op":"export_profile","id":profile["id"]}));
    let portable = exported["json"].as_str().unwrap();
    assert!(!portable.contains(sender.home.to_str().unwrap()));
    let contents: Value = serde_json::from_str(portable).unwrap();
    assert_eq!(contents["schema"], 1);
    assert_eq!(contents["assets"][0]["bytes_hex"], PNG);
    let receiver = Fixture::new();
    let imported = receiver.ok(json!({"op":"import_profile","json":portable}));
    assert_eq!(imported["appearance"], profile["appearance"]);
    assert_eq!(imported["fastflags_json"], fixture_draft());
    assert_eq!(imported["asset_ids"], profile["asset_ids"]);
    assert_eq!(imported["name"], profile["name"]);
    assert_eq!(receiver.ok(json!({"op":"state"}))["active_id"], "default");
    assert_eq!(
        receiver.ok(json!({"op":"asset","id":asset["id"]}))["bytes_hex"],
        PNG
    );
    let second = receiver.ok(json!({"op":"import_profile","json":portable}));
    assert_eq!(second["name"], "Con cursor (2)");
    assert_eq!(
        receiver.ok(json!({"op":"state"}))["assets"]
            .as_array()
            .unwrap()
            .len(),
        1
    );
}

#[test]
fn imported_assets_use_digests_and_never_replace_an_existing_display_name() {
    let fixture = Fixture::new();
    let asset = fixture.import_cursor();
    assert_eq!(asset, fixture.ok(json!({"op":"import_asset","kind":"cursor","name":"Otro.png","bytes_hex":PNG.to_uppercase()})));
    let visual = fixture
        .ok(json!({"op":"import_asset","kind":"visual","name":"Mi imagen.png","bytes_hex":PNG}));
    assert_ne!(asset["id"], visual["id"]);
    assert_eq!(visual["format"], "png");
    let profile = fixture.ok(create("Con copia", vec![&asset["id"]]));
    let backup = fixture.ok(json!({"op":"backup","id":profile["id"]}));
    fixture.error(
        json!({"op":"delete_asset","id":asset["id"]}),
        "asset_in_use",
    );
    fixture.ok(json!({"op":"delete","id":profile["id"]}));
    fixture.error(
        json!({"op":"delete_asset","id":asset["id"]}),
        "asset_in_use",
    );
    fixture.ok(json!({"op":"delete_backup","id":backup["id"]}));
    fixture.ok(json!({"op":"delete_asset","id":asset["id"]}));
    fixture.error(json!({"op":"asset","id":asset["id"]}), "missing_asset");
    let blob = format!("{}.asset", asset["id"].as_str().unwrap());
    assert!(!fixture.root.join(blob).exists());
}

#[test]
fn rejects_bad_formats_oversized_resources_and_invalid_drafts() {
    let fixture = Fixture::new();
    fixture.error(
        json!({"op":"import_asset","kind":"cursor","name":"../cruz.png","bytes_hex":PNG}),
        "invalid_name",
    );
    fixture.error(
        json!({"op":"import_asset","kind":"cursor","name":"cruz.png","bytes_hex":"0000zz"}),
        "invalid_asset",
    );
    fixture.error(json!({"op":"import_asset","kind":"cursor","name":"cruz.png","bytes_hex":&PNG[..PNG.len()-10]}), "invalid_asset");
    fixture.error(
        json!({"op":"import_asset","kind":"sound","name":"cruz.wav","bytes_hex":PNG}),
        "invalid_asset",
    );
    fixture.error(json!({"op":"import_asset","kind":"cursor","name":"cruz.png","bytes_hex":"00".repeat(1_048_577)}), "too_large");
    let mut incorrect = create("JSON inválido", vec![]);
    incorrect["fastflags_json"] = json!("{\"same\":1,\"same\":2}");
    fixture.error(incorrect, "invalid_fastflags");
    fixture.error(
        create("Referencias", vec![&json!("c".repeat(64))]),
        "invalid_reference",
    );
    assert_eq!(fixture.ok(json!({"op":"state"}))["assets"], json!([]));
}

#[test]
fn rejected_portable_documents_leave_no_partially_imported_resources() {
    let sender = Fixture::new();
    let info = sender.import_cursor();
    let profile = sender.ok(create("Perfil importable", vec![&info["id"]]));
    let portable = sender.ok(json!({"op":"export_profile","id":profile["id"]}));
    let mut portable: Value = serde_json::from_str(portable["json"].as_str().unwrap()).unwrap();
    let receiver = Fixture::new();
    let before = receiver.ok(json!({"op":"state"}));
    portable["schema"] = json!(2);
    receiver.error(
        json!({"op":"import_profile","json":portable.to_string()}),
        "unsupported_schema",
    );
    portable["schema"] = json!(1);
    portable["assets"][0]["size"] = json!(13);
    receiver.error(
        json!({"op":"import_profile","json":portable.to_string()}),
        "asset_corrupt",
    );
    let duplicated = r#"{"schema":1,"schema":1,"assets":[],"profile":{}}"#;
    receiver.error(
        json!({"op":"import_profile","json":duplicated}),
        "invalid_json",
    );
    assert_eq!(receiver.ok(json!({"op":"state"})), before);
    assert!(
        !fs::read_dir(&receiver.root)
            .unwrap()
            .flatten()
            .any(|entry| entry.path().extension().is_some_and(|ext| ext == "asset"))
    );
}

#[test]
fn blob_damage_is_reported_and_matching_input_can_rehydrate_it() {
    let fixture = Fixture::new();
    let asset = fixture.import_cursor();
    let profile = fixture.ok(create("Mi perfil", vec![&asset["id"]]));
    let original = fixture.ok(json!({"op":"export_profile","id":profile["id"]}));
    let backup = fixture.ok(json!({"op":"backup","id":profile["id"]}));
    let file = fixture
        .root
        .join(format!("{}.asset", asset["id"].as_str().unwrap()));
    fs::write(&file, b"bad").unwrap();
    fixture.error(json!({"op":"asset","id":asset["id"]}), "asset_corrupt");
    fixture.error(
        json!({"op":"restore_backup","id":backup["id"]}),
        "asset_corrupt",
    );
    fixture.error(
        json!({"op":"export_profile","id":profile["id"]}),
        "asset_corrupt",
    );
    assert_eq!(fixture.import_cursor(), asset);
    assert_eq!(
        fixture.ok(json!({"op":"export_profile","id":profile["id"]})),
        original
    );
    fs::remove_file(file).unwrap();
    fixture.error(json!({"op":"asset","id":asset["id"]}), "asset_corrupt");
    fixture.ok(json!({"op":"import_profile","json":original["json"]}));
    assert_eq!(
        fixture.ok(json!({"op":"asset","id":asset["id"]}))["bytes_hex"],
        PNG
    );
}

#[test]
fn library_damage_never_recovers_by_overwriting_data() {
    let fixture = Fixture::new();
    fixture.ok(create("Antes", Vec::new()));
    let manifest = fixture.root.join("library.json");
    fs::write(&manifest, b"damaged").unwrap();
    fixture.error(json!({"op":"state"}), "store_corrupt");
    fixture.error(create("Después", Vec::new()), "store_corrupt");
    assert_eq!(fs::read(&manifest).unwrap(), b"damaged");
}

#[test]
fn requests_cannot_use_other_roots_or_traversal_references() {
    let fixture = Fixture::new();
    let root = fixture.home.join("Roblox.app");
    fs::create_dir(&root).unwrap();
    for forbidden in [
        root.join("dev.posho.FerruBlox/Customization"),
        fixture.home.join("dev.posho.FerruBlox/Config"),
        fixture
            .home
            .join("nested/../dev.posho.FerruBlox/Customization"),
    ] {
        let response = reply(&json!({"op":"state","root":forbidden}));
        assert_eq!(response["error"]["code"], "unsafe_path", "{response}");
    }
    fixture.error(json!({"op":"asset","id":"../../secret"}), "missing_asset");
    fixture.error(json!({"op":"state","unexpected":true}), "invalid_request");
}

#[cfg(unix)]
#[test]
fn library_and_blob_symlinks_are_rejected_without_following_them() {
    use std::os::unix::fs::{PermissionsExt, symlink};
    let fixture = Fixture::new();
    let asset = fixture.import_cursor();
    let outside = fixture.home.join("outside");
    fs::write(&outside, b"maintain this").unwrap();
    let file = fixture
        .root
        .join(format!("{}.asset", asset["id"].as_str().unwrap()));
    assert_eq!(
        fs::metadata(&file).unwrap().permissions().mode() & 0o777,
        0o600
    );
    fs::remove_file(&file).unwrap();
    symlink(&outside, &file).unwrap();
    fixture.error(json!({"op":"asset","id":asset["id"]}), "unsafe_path");
    fixture.error(
        json!({"op":"import_asset","kind":"cursor","name":"Mi cursor.png","bytes_hex":PNG}),
        "unsafe_path",
    );
    let manifest = fixture.root.join("library.json");
    fs::remove_file(&manifest).unwrap();
    symlink(&outside, manifest).unwrap();
    fixture.error(create("Nuevo", Vec::new()), "unsafe_path");
    assert_eq!(fs::read(outside).unwrap(), b"maintain this");
}
