use ferrublox_library::request;
use serde_json::{Value, json};
use std::{
    fs,
    path::PathBuf,
    sync::atomic::{AtomicUsize, Ordering},
};

const A: &str = "5421C162-94D5-4625-85CC-407830A3075A";
const B: &str = "5BEC2072-0377-4F43-841F-D649B360D71B";
const SESSION: &str = "6D068192-A479-42C0-8609-4A028F8C70CC";
const DATE: u64 = 1_796_857_400_000;
static NEXT_FIXTURE: AtomicUsize = AtomicUsize::new(0);

struct Fixture {
    support: PathBuf,
    root: PathBuf,
}

impl Fixture {
    fn new() -> Self {
        let support = std::env::temp_dir().join(format!(
            "ferrublox-library-test-{}-{}",
            std::process::id(),
            NEXT_FIXTURE.fetch_add(1, Ordering::Relaxed),
        ));
        fs::create_dir(&support).unwrap();
        let root = support.join("dev.posho.FerruBlox/Library");
        Self { support, root }
    }

    fn call(&self, mut input: Value) -> Value {
        input["root"] = json!(self.root);
        call(&input)
    }

    fn ok(&self, input: Value) -> Value {
        let reply = self.call(input);
        assert_ok(&reply)
    }

    fn error(&self, input: Value, code: &str) {
        assert_error(&self.call(input), code);
    }
}

impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.support);
    }
}

fn call(input: &Value) -> Value {
    serde_json::from_str(&request(&serde_json::to_vec(input).unwrap())).unwrap()
}

fn assert_ok(response: &Value) -> Value {
    assert_eq!(response["ok"], true, "{response}");
    response["value"].clone()
}

fn assert_error(response: &Value, code: &str) {
    assert_eq!(response["ok"], false, "{response}");
    assert_eq!(response["error"]["code"], code, "{response}");
}

fn entry(id: &str, place: Option<u64>, date_ms: u64, verified: bool) -> Value {
    json!({
        "id": id, "place_id": place, "date_ms": date_ms,
        "outcome": if verified { if place.is_some() { "experience" } else { "started" } } else { "failure" },
        "player_verified": verified, "version": verified.then_some("0.748.0.7481526"),
    })
}

#[test]
fn parses_one_canonical_number_and_discards_query_slug_and_fragment() {
    for input in [
        "42",
        "00042",
        "  42\n",
        "https://roblox.com/games/42",
        "https://www.roblox.com/games/00042/",
        "HTTPS://WWW.ROBLOX.COM/games/42/Public-Name/?tracking=private#more",
        "https://www.roblox.com/games/42/Other-Name?privateServerLinkCode=NeverRetained",
    ] {
        let response = call(&json!({"op":"parse","input":input}));
        assert_eq!(assert_ok(&response), json!({"place_id":42}));
        assert!(!response.to_string().contains("NeverRetained"));
    }
    assert_eq!(
        assert_ok(&call(&json!({"op":"parse","input":"9223372036854775807"})))["place_id"],
        i64::MAX as u64,
    );
}

#[test]
fn rejects_invalid_ids_and_urls_outside_the_official_experience_route() {
    for input in [
        "",
        "-1",
        "+1",
        "0",
        "1 2",
        "１２３",
        "1e9",
        "9223372036854775808",
        "https://roblox.com.evil.example/games/42",
        "https://roblox.com@evil.example/games/42",
        "https://evil.example@roblox.com/games/42",
        "https://roblox.com:443/games/42",
        "https://roblox.com./games/42",
        "http://roblox.com/games/42",
        "roblox://experiences/start?placeId=42",
        "https://roblox.com/share?type=Server&code=secret",
        "https://roblox.com/games/42/other/extra",
        "https://roblox.com/games/42//",
        "https://roblox.com/games/%34%32",
        "https://roblox.com/games/0",
        "https://roblox.com/games/42/..",
        "https://roblox.com/games/42\0",
    ] {
        assert_error(&call(&json!({"op":"parse","input":input})), "invalid_place");
    }
    assert_error(
        &call(&json!({"op":"parse","input":"2".repeat(2049)})),
        "invalid_place",
    );
}

#[test]
fn favorites_and_collections_persist_and_deduplicate() {
    let fixture = Fixture::new();
    let favorites = fixture.ok(json!({"op":"favorite","place_id":42,"enabled":true}));
    let repeat = fixture.ok(json!({"op":"favorite","place_id":42,"enabled":true}));
    assert_eq!(favorites, repeat);
    assert!(favorites["favorites"][0]["added_ms"].as_u64().unwrap() > 0);
    let collection = fixture.ok(json!({"op":"create_collection","name":"  Exploración  "}));
    let id = collection["collections"][0]["id"].as_str().unwrap();
    assert_eq!(collection["collections"][0]["name"], "Exploración");
    fixture.error(
        json!({"op":"create_collection","name":"exploración"}),
        "duplicate_name",
    );
    fixture.error(
        json!({"op":"create_collection","name":"  "}),
        "invalid_name",
    );
    fixture.error(
        json!({"op":"create_collection","name":"a\nb"}),
        "invalid_name",
    );
    fixture.error(
        json!({"op":"collection_member","id":id,"place_id":17,"enabled":true}),
        "missing_favorite",
    );
    fixture.ok(json!({"op":"collection_member","id":id,"place_id":42,"enabled":true}));
    fixture.ok(json!({"op":"collection_member","id":id,"place_id":42,"enabled":true}));
    fixture.ok(json!({"op":"rename_collection","id":id,"name":"Arquitectura"}));
    assert_eq!(
        fixture.ok(json!({"op":"state"}))["collections"],
        json!([{"id":id,"name":"Arquitectura","place_ids":[42]}]),
    );
    let state = fixture.ok(json!({"op":"favorite","place_id":42,"enabled":false}));
    assert_eq!(state["favorites"], json!([]));
    assert_eq!(state["collections"][0]["place_ids"], json!([]));
    let removed = fixture.ok(json!({"op":"remove_collection","id":id}));
    assert_eq!(removed["collections"], json!([]));
}

#[test]
fn history_opt_in_preserves_requested_distinction_and_prefers_explicit_erasure() {
    let fixture = Fixture::new();
    let launch = entry(A, Some(42), DATE, true);
    let disabled = fixture.ok(json!({"op":"record","entry":launch}));
    assert_eq!(disabled["history_enabled"], false);
    assert_eq!(disabled["history"], json!([]));
    assert!(!fixture.root.join("library.json").exists());

    fixture.ok(json!({"op":"set_history","enabled":true}));
    let state = fixture.ok(json!({"op":"record","entry":launch}));
    let recorded = &state["history"][0];
    assert_eq!(recorded["place_id"], 42);
    assert_eq!(recorded["outcome"], "experience");
    assert_eq!(recorded["player_verified"], true);
    assert_eq!(recorded["duration_ms"], Value::Null);
    assert!(recorded.get("confirmed_place_id").is_none());
    assert_eq!(fixture.ok(json!({"op":"record","entry":launch})), state);

    let disabled = fixture.ok(json!({"op":"set_history","enabled":false}));
    assert_eq!(disabled["history_enabled"], false);
    assert_eq!(disabled["history"].as_array().unwrap().len(), 1);
    assert_eq!(
        fixture.ok(json!({"op":"record","entry":entry(B,Some(42),DATE+1,false)})),
        disabled,
    );
    assert_eq!(
        fixture.ok(json!({"op":"clear_history"}))["history"],
        json!([])
    );
}

#[test]
fn rejects_trace_payloads_with_private_fields_or_unverified_process_claims() {
    let fixture = Fixture::new();
    fixture.ok(json!({"op":"set_history","enabled":true}));
    let good = entry(A, Some(42), DATE, true);
    let mut invalid = good.clone();
    invalid["access_code"] = json!("private_credential_never_persisted");
    fixture.error(json!({"op":"record","entry":invalid}), "invalid_request");
    for (field, value) in [
        ("version", json!("0.748.0 token")),
        ("version", json!("0..1")),
        ("id", json!("../../timing")),
        ("date_ms", json!(0)),
        ("place_id", json!(0)),
        ("place_id", Value::Null),
        ("player_verified", json!(false)),
    ] {
        let mut invalid = good.clone();
        invalid[field] = value;
        fixture.error(json!({"op":"record","entry":invalid}), "invalid_history");
    }
    let mut failed = entry(B, Some(42), DATE, false);
    failed["duration_ms"] = json!(5000);
    fixture.error(json!({"op":"record","entry":failed}), "invalid_history");
    assert_eq!(fixture.ok(json!({"op":"state"}))["history"], json!([]));
    let stored = fs::read_to_string(fixture.root.join("library.json")).unwrap();
    assert!(!stored.contains("private_credential"));
}

#[test]
fn performance_links_require_verified_processes_and_respond_to_erasure() {
    let fixture = Fixture::new();
    fixture.ok(json!({"op":"set_history","enabled":true}));
    fixture.ok(json!({"op":"record","entry":entry(A,Some(42),DATE,true)}));
    fixture.ok(json!({"op":"record","entry":entry(B,None,DATE+1,false)}));
    fixture.error(
        json!({"op":"associate_performance","id":B,"performance_id":SESSION,"duration_ms":1000}),
        "unverified_player",
    );
    let state = fixture.ok(json!({
        "op":"associate_performance","id":A.to_lowercase(),"performance_id":SESSION,"duration_ms":2000,
    }));
    assert_eq!(state["history"][1]["performance_id"], SESSION);
    assert_eq!(state["history"][1]["duration_ms"], 2000);
    fixture.ok(json!({"op":"set_history","enabled":false}));
    let detached = fixture
        .ok(json!({"op":"disassociate_performance","performance_id":SESSION.to_lowercase()}));
    assert_eq!(detached["history"][1]["performance_id"], Value::Null);
    assert_eq!(detached["history"][1]["duration_ms"], Value::Null);
    let removed = fixture.ok(json!({"op":"remove_history","id":A.to_lowercase()}));
    assert_eq!(removed["history"].as_array().unwrap().len(), 1);
    assert_eq!(removed["history"][0]["id"], B);
}

#[test]
fn bounded_history_retains_the_newest_hundred_without_duplicates() {
    let fixture = Fixture::new();
    fixture.ok(json!({"op":"set_history","enabled":true}));
    for nth in 0..101 {
        let id = format!("5421C162-94D5-4625-85CC-{nth:012X}");
        fixture.ok(json!({"op":"record","entry":entry(&id,None,DATE+nth,true)}));
    }
    let state = fixture.ok(json!({"op":"state"}));
    let entries = state["history"].as_array().unwrap();
    assert_eq!(entries.len(), 100);
    assert_eq!(entries[0]["date_ms"], DATE + 100);
    assert_eq!(entries[99]["date_ms"], DATE + 1);
}

#[test]
fn favorite_and_collection_limits_preserve_existing_state() {
    let fixture = Fixture::new();
    for nth in 1..=200 {
        fixture.ok(json!({"op":"favorite","place_id":nth,"enabled":true}));
    }
    fixture.error(
        json!({"op":"favorite","place_id":201,"enabled":true}),
        "store_full",
    );
    for nth in 1..=24 {
        fixture.ok(json!({"op":"create_collection","name":format!("Group {nth}")}));
    }
    fixture.error(
        json!({"op":"create_collection","name":"Group 25"}),
        "store_full",
    );
    let state = fixture.ok(json!({"op":"state"}));
    assert_eq!(state["favorites"].as_array().unwrap().len(), 200);
    assert_eq!(state["collections"].as_array().unwrap().len(), 24);
}

#[test]
fn rejects_bad_schema_and_protected_roots_without_replacing_existing_bytes() {
    let fixture = Fixture::new();
    fixture.ok(json!({"op":"state"}));
    assert_error(
        &call(&json!({"op":"state","root":fixture.support.join("dev.posho.FerruBlox/Config")})),
        "unsafe_path",
    );
    for parent in ["Roblox.app", "com.roblox.RobloxPlayer", "roblox"] {
        let path = fixture.support.join(parent);
        fs::create_dir(&path).unwrap();
        assert_error(
            &call(&json!({"op":"state","root":path.join("dev.posho.FerruBlox/Library")})),
            "unsafe_path",
        );
    }
    fixture.error(json!({"op":"state","unexpected":true}), "invalid_request");
    let index = fixture.root.join("library.json");
    fs::write(&index, b"{\"schema\":2}").unwrap();
    fixture.error(
        json!({"op":"favorite","place_id":42,"enabled":true}),
        "store_corrupt",
    );
    assert_eq!(fs::read(index).unwrap(), b"{\"schema\":2}");
}

#[cfg(unix)]
#[test]
fn refuses_symlinked_manifest_and_keeps_regular_index_private() {
    use std::os::unix::fs::{PermissionsExt, symlink};

    let fixture = Fixture::new();
    fixture.ok(json!({"op":"favorite","place_id":42,"enabled":true}));
    let index = fixture.root.join("library.json");
    assert_eq!(
        fs::metadata(&index).unwrap().permissions().mode() & 0o777,
        0o600
    );
    let external = fixture.support.join("external");
    fs::write(&external, b"unchanged").unwrap();
    fs::remove_file(&index).unwrap();
    symlink(&external, &index).unwrap();
    fixture.error(json!({"op":"state"}), "unsafe_path");
    assert_eq!(fs::read(external).unwrap(), b"unchanged");
}
