//! Protocol version acceptance and 0.1 → 0.2 restore compatibility
//! (ADR 0003, ADR 0008).

use aiux_protocol::{check_protocol_version, ProtocolError, PROTOCOL_VERSION};
use aiux_session::AiuxSession;
use serde_json::{json, Value};

fn session_created(envelope: &str, payload: &str) -> String {
    json!({
        "eventId": "ev-0",
        "sessionId": "s1",
        "sequence": 0,
        "timestamp": "2026-01-01T00:00:00Z",
        "type": "session.created",
        "protocolVersion": envelope,
        "payload": {"protocolVersion": payload, "session": {"id": "s1"}},
    })
    .to_string()
}

#[test]
fn current_version_is_0_2() {
    assert_eq!(PROTOCOL_VERSION, "0.2");
}

#[test]
fn accepts_0_1_and_0_2() {
    for version in ["0.1", "0.2"] {
        check_protocol_version(version).unwrap();
        AiuxSession::create(&format!(r#"{{"protocolVersion":"{version}"}}"#)).unwrap();
        let mut session = AiuxSession::create("{}").unwrap();
        let report = session
            .dispatch(&session_created(version, version))
            .unwrap();
        assert_eq!(report.applied, 1);
    }
}

#[test]
fn rejects_0_3() {
    let unsupported =
        |r: Result<(), ProtocolError>| matches!(r, Err(ProtocolError::Unsupported { .. }));
    assert!(unsupported(check_protocol_version("0.3")));
    assert!(unsupported(
        AiuxSession::create(r#"{"protocolVersion":"0.3"}"#).map(drop)
    ));
    for (envelope, payload) in [("0.3", "0.2"), ("0.2", "0.3")] {
        let mut session = AiuxSession::create("{}").unwrap();
        assert!(unsupported(
            session
                .dispatch(&session_created(envelope, payload))
                .map(drop)
        ));
    }
    assert!(unsupported(
        AiuxSession::restore(r#"{"protocolVersion":"0.3"}"#).map(drop)
    ));
}

/// A `serialize()` payload exactly as a 0.1 build wrote it, including a
/// buffered 0.1 event still waiting for sequence 4.
const PERSISTED_0_1: &str = r#"{
  "protocolVersion": "0.1",
  "sessionId": "s1",
  "nextExpectedSequence": 4,
  "seenEventIds": ["a", "b", "c", "d", "f"],
  "bufferedEvents": [{
    "eventId": "f", "sessionId": "s1", "sequence": 5,
    "timestamp": "2026-01-01T00:00:05Z", "type": "run.completed",
    "protocolVersion": "0.1",
    "payload": {"protocolVersion": "0.1", "runId": "r1"}
  }],
  "state": {
    "session": {"id": "s1"},
    "activeRunId": "r1",
    "runs": [{"id": "r1", "status": "running"}],
    "tools": [{"id": "t1", "name": "search", "status": "running",
               "progress": {"current": 1.0}}],
    "messages": [{"id": "m1", "role": "assistant", "status": "streaming",
      "parts": [
        {"type": "text", "id": "p1", "text": "Hel"},
        {"type": "attachment", "id": "p2", "attachment": {"name": "a.pdf"}}
      ]}]
  }
}"#;

#[test]
fn restores_0_1_state_and_keeps_going() {
    let mut session = AiuxSession::restore(PERSISTED_0_1).unwrap();
    let report = session
        .dispatch(
            &json!({
                "eventId": "e", "sessionId": "s1", "sequence": 4,
                "timestamp": "2026-01-01T00:00:04Z", "type": "text.delta",
                "protocolVersion": "0.2",
                "payload": {"protocolVersion": "0.2", "messageId": "m1",
                            "partId": "p1", "delta": "lo"},
            })
            .to_string(),
        )
        .unwrap();
    assert_eq!(report.applied, 2, "the buffered 0.1 event drains");

    let saved = session.serialize().unwrap();
    let value: Value = serde_json::from_str(&saved).unwrap();
    assert_eq!(value["protocolVersion"], "0.2");
    assert_eq!(value["state"]["messages"][0]["parts"][0]["text"], "Hello");
    assert_eq!(value["state"]["runs"][0]["status"], "completed");
    AiuxSession::restore(&saved).unwrap();
}

fn event_0_1(sequence: u64, kind: &str, payload: Value) -> String {
    json!({
        "eventId": format!("ev-{sequence}"), "sessionId": "s1", "sequence": sequence,
        "timestamp": "2026-01-01T00:00:00Z", "type": kind,
        "protocolVersion": "0.1", "payload": payload,
    })
    .to_string()
}

/// Values 0.1 accepted as unknown fields under names 0.2 now types.
fn unknown_attachments() -> Vec<Value> {
    vec![
        json!({"state": "queued", "progress": "50%", "errorText": {"code": 7}}),
        json!({"state": 3, "progress": [1], "errorText": false}),
        json!({"state": null, "progress": null, "errorText": null}),
        // Recognised and unrecognised values side by side.
        json!({"state": "done", "progress": {"pct": 1}, "errorText": "x"}),
    ]
}

fn unknown_usages() -> Vec<Value> {
    vec![
        json!("12 tokens"),
        json!(12),
        json!([1, 2]),
        json!(null),
        json!({"inputTokens": "ten", "vendor": "x"}),
        json!({"outputTokens": -1}),
    ]
}

#[test]
fn replays_0_1_events_with_unknown_shaped_attachment_fields_and_usage() {
    for (attachment, usage) in unknown_attachments()
        .into_iter()
        .cycle()
        .zip(unknown_usages())
    {
        let mut session = AiuxSession::create("{}").unwrap();
        let part = json!({"type": "attachment", "id": "p1", "attachment": attachment});
        for event in [
            event_0_1(
                0,
                "message.created",
                json!({"message": {"id": "m1", "role": "user", "parts": [part]}}),
            ),
            event_0_1(
                1,
                "run.started",
                json!({"run": {"id": "r1", "status": "running", "usage": usage}}),
            ),
            // 0.1 ignored unknown payload fields on `run.completed`.
            event_0_1(2, "run.completed", json!({"runId": "r1", "usage": usage})),
        ] {
            assert_eq!(session.dispatch(&event).unwrap().applied, 1);
        }

        let saved = session.serialize().unwrap();
        let restored = AiuxSession::restore(&saved).unwrap();
        assert_eq!(restored.serialize().unwrap(), saved);
        let value: Value = serde_json::from_str(&saved).unwrap();
        assert_eq!(value["state"]["messages"][0]["parts"][0], part);
        assert_eq!(value["state"]["runs"][0]["usage"], usage);
    }
}

#[test]
fn restores_0_1_state_with_unknown_shaped_attachment_fields_and_usage() {
    for (attachment, usage) in unknown_attachments()
        .into_iter()
        .cycle()
        .zip(unknown_usages())
    {
        let mut persisted: Value = serde_json::from_str(PERSISTED_0_1).unwrap();
        persisted["state"]["messages"][0]["parts"][1]["attachment"] = attachment.clone();
        persisted["state"]["runs"][0]["usage"] = usage.clone();

        let session = AiuxSession::restore(&persisted.to_string()).unwrap();
        let value: Value = serde_json::from_str(&session.serialize().unwrap()).unwrap();
        assert_eq!(
            value["state"]["messages"][0]["parts"][1]["attachment"],
            attachment
        );
        assert_eq!(value["state"]["runs"][0]["usage"], usage);
    }
}

#[test]
fn recognised_usage_replaces_an_unrecognised_one() {
    let mut session = AiuxSession::create("{}").unwrap();
    for event in [
        event_0_1(
            0,
            "run.started",
            json!({"run": {"id": "r1", "status": "running", "usage": "n/a"}}),
        ),
        event_0_1(
            1,
            "run.completed",
            json!({"runId": "r1", "usage": {"inputTokens": 5}}),
        ),
    ] {
        session.dispatch(&event).unwrap();
    }
    let saved = session.serialize().unwrap();
    assert_eq!(saved.matches("\"usage\"").count(), 1);
    let value: Value = serde_json::from_str(&saved).unwrap();
    assert_eq!(
        value["state"]["runs"][0]["usage"],
        json!({"inputTokens": 5})
    );
}

#[test]
fn out_of_range_attachment_progress_from_0_1_is_kept_as_written() {
    let mut session = AiuxSession::create("{}").unwrap();
    let part = json!({"type": "attachment", "id": "p1", "attachment": {"progress": 50}});
    for event in [
        event_0_1(
            0,
            "message.created",
            json!({"message": {"id": "m1", "role": "user", "parts": [part]}}),
        ),
        event_0_1(
            1,
            "part.added",
            json!({"messageId": "m1", "part":
                   {"type": "image", "id": "p2", "attachment": {"progress": -1}}}),
        ),
        event_0_1(
            2,
            "part.updated",
            json!({"messageId": "m1", "partId": "p1", "part": part}),
        ),
    ] {
        assert_eq!(session.dispatch(&event).unwrap().applied, 1);
    }
    let value: Value = serde_json::from_str(&session.serialize().unwrap()).unwrap();
    assert_eq!(value["state"]["messages"][0]["parts"][0], part);
    assert_eq!(
        value["state"]["messages"][0]["parts"][1]["attachment"]["progress"],
        -1
    );
}
