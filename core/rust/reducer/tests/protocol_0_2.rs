//! Reducer behaviour added in Protocol 0.2 (ADR 0008). Driven through wire
//! JSON so the tests pin the camelCase contract renderers decode.

use aiux_protocol::{AiuxEvent, ProtocolError};
use aiux_reducer::{reduce, SessionState, MAX_STEP_DEPTH};
use serde_json::{json, Value};

fn apply(state: &mut SessionState, kind: &str, payload: Value) -> Result<(), ProtocolError> {
    let event: AiuxEvent = serde_json::from_value(json!({
        "eventId": "e",
        "sessionId": "s1",
        "sequence": 0,
        "timestamp": "2026-01-01T00:00:00Z",
        "type": kind,
        "protocolVersion": "0.2",
        "payload": payload,
    }))
    .unwrap();
    reduce(state, &event)
}

fn with_message(parts: Value) -> SessionState {
    let mut state = SessionState::default();
    apply(
        &mut state,
        "message.created",
        json!({"message": {"id": "m1", "role": "assistant", "parts": parts}}),
    )
    .unwrap();
    state
}

fn part(state: &SessionState, index: usize) -> Value {
    serde_json::to_value(&state.messages.get("m1").unwrap().parts[index]).unwrap()
}

/// One fully-populated instance of every 0.2 part kind.
fn new_parts() -> Vec<Value> {
    vec![
        json!({"type": "reasoning", "id": "p-reasoning", "text": "Thinking",
               "state": "streaming", "durationMs": 1200, "future": true}),
        json!({"type": "steps", "id": "p-steps", "variant": "subagent",
               "title": "Researcher", "description": "Finds sources",
               "status": "running", "model": "m-small", "durationMs": 40,
               "task": "Find the spec", "tools": ["search"], "output": "Found it",
               "items": [{"id": "s1", "title": "Search", "status": "complete",
                          "detail": "2 queries", "icon": "search",
                          "files": ["a.rs"], "results": ["docs.rs"], "future": 1,
                          "items": [{"id": "s1a", "title": "Fetch",
                                     "status": "pending"}]}]}),
        json!({"type": "checkpoint", "id": "p-checkpoint", "label": "Before edit"}),
        json!({"type": "suggestions", "id": "p-suggestions",
               "items": [{"id": "a", "label": "Explain", "prompt": "Explain it"},
                         {"id": "b", "label": "Test"}]}),
        json!({"type": "fileTree", "id": "p-tree", "selectedPath": "src/lib.rs",
               "entries": [{"path": "src", "kind": "folder"},
                           {"path": "src/lib.rs", "kind": "file"}]}),
        json!({"type": "stackTrace", "id": "p-trace", "errorType": "TypeError",
               "message": "x is undefined", "raw": "TypeError: x is undefined",
               "frames": [{"functionName": "run", "file": "a.ts", "line": 3,
                           "column": 7, "internal": false},
                          {"internal": true}]}),
        json!({"type": "terminal", "id": "p-terminal", "command": "cargo test",
               "output": "running", "status": "error", "exitCode": -1}),
        json!({"type": "testResults", "id": "p-tests", "durationMs": 90,
               "suites": [{"name": "core", "tests": [
                   {"name": "a", "status": "passed", "durationMs": 1},
                   {"name": "b", "status": "failed", "errorMessage": "boom",
                    "errorStack": "at b"},
                   {"name": "c", "status": "skipped"},
                   {"name": "d", "status": "running"}]}]}),
    ]
}

#[test]
fn part_added_round_trips_every_new_kind() {
    let mut state = with_message(json!([]));
    for expected in new_parts() {
        apply(
            &mut state,
            "part.added",
            json!({"messageId": "m1", "part": expected}),
        )
        .unwrap();
    }
    let parts = &state.messages.get("m1").unwrap().parts;
    for (stored, expected) in parts.iter().zip(new_parts()) {
        assert_eq!(stored.id(), expected["id"].as_str().unwrap());
        assert_eq!(stored.kind(), expected["type"].as_str().unwrap());
        assert_eq!(serde_json::to_value(stored).unwrap(), expected);
    }
    // The whole state survives persistence round-tripping.
    let json = serde_json::to_string(&state).unwrap();
    assert_eq!(serde_json::from_str::<SessionState>(&json).unwrap(), state);
}

#[test]
fn part_updated_replaces_a_new_part_in_place() {
    let mut state = with_message(json!([
        {"type": "reasoning", "id": "p1", "text": "a", "state": "streaming"}
    ]));
    let done = json!({"type": "reasoning", "id": "p1", "text": "a", "state": "done",
                      "durationMs": 5});
    apply(
        &mut state,
        "part.updated",
        json!({"messageId": "m1", "partId": "p1", "part": done}),
    )
    .unwrap();
    assert_eq!(part(&state, 0), done);
}

#[test]
fn unknown_step_status_is_rejected() {
    let mut state = with_message(json!([]));
    let err = apply(
        &mut state,
        "part.added",
        json!({"messageId": "m1", "part": {"type": "steps", "id": "p1",
               "variant": "plan", "status": "paused", "items": []}}),
    )
    .unwrap_err();
    assert!(matches!(err, ProtocolError::InvalidEvent { .. }));
}

#[test]
fn text_delta_appends_to_reasoning_text_and_terminal_output() {
    let mut state = with_message(json!([
        {"type": "reasoning", "id": "p1", "text": "Th"},
        {"type": "terminal", "id": "p2", "output": "$ ", "status": "running"}
    ]));
    for (part_id, delta) in [("p1", "ink"), ("p2", "ok\n")] {
        apply(
            &mut state,
            "text.delta",
            json!({"messageId": "m1", "partId": part_id, "delta": delta}),
        )
        .unwrap();
    }
    assert_eq!(part(&state, 0)["text"], "Think");
    assert_eq!(part(&state, 1)["output"], "$ ok\n");
}

#[test]
fn text_delta_still_rejects_non_text_parts() {
    let mut state = with_message(json!([
        {"type": "checkpoint", "id": "p1", "label": "x"}
    ]));
    let err = apply(
        &mut state,
        "text.delta",
        json!({"messageId": "m1", "partId": "p1", "delta": "y"}),
    )
    .unwrap_err();
    assert!(matches!(err, ProtocolError::InvalidEvent { .. }));
}

fn with_tool() -> SessionState {
    let mut state = SessionState::default();
    apply(
        &mut state,
        "tool.started",
        json!({"tool": {"id": "t1", "name": "search", "status": "running",
               "input": {"q": "a"}}}),
    )
    .unwrap();
    state
}

fn tool(state: &SessionState) -> Value {
    serde_json::to_value(state.tools.get("t1").unwrap()).unwrap()
}

#[test]
fn tool_progress_input_replaces_tool_input() {
    let mut state = with_tool();
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "progress": {"current": 1}, "input": {"q": "ab"}}),
    )
    .unwrap();
    assert_eq!(tool(&state)["input"], json!({"q": "ab"}));
    assert_eq!(tool(&state)["progress"], json!({"current": 1.0}));
}

#[test]
fn tool_progress_without_input_keeps_tool_input() {
    let mut state = with_tool();
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "progress": {"label": "go"}}),
    )
    .unwrap();
    assert_eq!(tool(&state)["input"], json!({"q": "a"}));
}

#[test]
fn tool_progress_with_only_input_keeps_progress() {
    let mut state = with_tool();
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "progress": {"label": "go"}}),
    )
    .unwrap();
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "input": {"q": "abc"}}),
    )
    .unwrap();
    assert_eq!(tool(&state)["input"], json!({"q": "abc"}));
    assert_eq!(tool(&state)["progress"], json!({"label": "go"}));
}

#[test]
fn tool_progress_with_neither_progress_nor_input_is_rejected() {
    let mut state = with_tool();
    let err = apply(&mut state, "tool.progress", json!({"toolId": "t1"})).unwrap_err();
    assert!(matches!(err, ProtocolError::InvalidEvent { .. }));
}

fn request_approval(state: &mut SessionState, id: &str, tool_id: Option<&str>) {
    let mut approval = json!({"id": id, "prompt": "Run it?", "status": "requested"});
    if let Some(tool_id) = tool_id {
        approval["toolId"] = json!(tool_id);
    }
    apply(state, "approval.requested", json!({ "approval": approval })).unwrap();
}

#[test]
fn tool_input_is_locked_once_an_approval_references_the_tool() {
    for decision in [
        None,
        Some("approved"),
        Some("rejected"),
        Some("expired"),
        Some("executed"),
    ] {
        let mut state = with_tool();
        request_approval(&mut state, "a1", Some("t1"));
        let resolutions: &[&str] = match decision {
            None => &[],
            Some("executed") => &["approved", "executed"],
            Some(ref one) => std::slice::from_ref(one),
        };
        for decision in resolutions {
            apply(
                &mut state,
                "approval.resolved",
                json!({"approvalId": "a1", "resolution": {"decision": decision}}),
            )
            .unwrap();
        }
        let before = state.clone();
        for payload in [
            json!({"toolId": "t1", "input": {"q": "rm -rf"}}),
            json!({"toolId": "t1", "progress": {"label": "go"}, "input": {}}),
        ] {
            let err = apply(&mut state, "tool.progress", payload).unwrap_err();
            let ProtocolError::InvalidEvent { detail } = err else {
                panic!("expected invalidEvent, got {err:?}");
            };
            assert!(
                detail.contains("\"t1\"") && detail.contains("approval \"a1\""),
                "{detail}"
            );
        }
        assert_eq!(state, before, "a rejected event changes nothing");
    }
}

#[test]
fn locked_tool_still_accepts_identical_input_and_progress() {
    let mut state = with_tool();
    request_approval(&mut state, "a1", Some("t1"));
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "input": {"q": "a"}}),
    )
    .unwrap();
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "progress": {"label": "go"}}),
    )
    .unwrap();
    assert_eq!(tool(&state)["input"], json!({"q": "a"}));
    assert_eq!(tool(&state)["progress"], json!({"label": "go"}));
}

#[test]
fn approval_without_prior_input_locks_the_absent_input() {
    let mut state = SessionState::default();
    apply(
        &mut state,
        "tool.started",
        json!({"tool": {"id": "t1", "name": "search", "status": "running"}}),
    )
    .unwrap();
    request_approval(&mut state, "a1", Some("t1"));
    assert!(apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "input": {"q": "a"}}),
    )
    .is_err());
}

#[test]
fn tool_input_streams_until_its_own_approval_is_requested() {
    let mut state = with_tool();
    request_approval(&mut state, "other", Some("t2"));
    request_approval(&mut state, "untargeted", None);
    apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "input": {"q": "final"}}),
    )
    .unwrap();
    request_approval(&mut state, "a1", Some("t1"));
    assert_eq!(tool(&state)["input"], json!({"q": "final"}));
    assert!(apply(
        &mut state,
        "tool.progress",
        json!({"toolId": "t1", "input": {"q": "a"}}),
    )
    .is_err());
}

fn with_run(run: Value) -> SessionState {
    let mut state = SessionState::default();
    apply(&mut state, "run.started", json!({ "run": run })).unwrap();
    state
}

#[test]
fn run_completed_usage_is_stored_on_the_run() {
    let mut state = with_run(json!({"id": "r1", "status": "running"}));
    let usage = json!({"inputTokens": 10, "outputTokens": 20, "reasoningTokens": 3,
                       "cachedTokens": 4, "totalTokens": 30, "maxTokens": 200000,
                       "costUsd": 0.0125, "modelId": "m-large"});
    apply(
        &mut state,
        "run.completed",
        json!({"runId": "r1", "usage": usage}),
    )
    .unwrap();
    let run = serde_json::to_value(state.runs.get("r1").unwrap()).unwrap();
    assert_eq!(run["usage"], usage);
}

#[test]
fn run_completed_without_usage_keeps_usage_from_start() {
    let mut state = with_run(json!({"id": "r1", "status": "running",
                                    "usage": {"maxTokens": 100}}));
    apply(&mut state, "run.completed", json!({"runId": "r1"})).unwrap();
    let run = serde_json::to_value(state.runs.get("r1").unwrap()).unwrap();
    assert_eq!(run["usage"], json!({"maxTokens": 100}));
}

#[test]
fn attachment_upload_fields_round_trip() {
    for state_name in ["idle", "uploading", "processing", "error", "done"] {
        let expected = json!({"type": "attachment", "id": "p1", "attachment": {
            "name": "a.pdf", "state": state_name, "progress": 0.5,
            "errorText": "too large"}});
        let state = with_message(json!([expected]));
        assert_eq!(part(&state, 0), expected);
    }
}

#[test]
fn attachment_progress_outside_unit_range_is_rejected() {
    for (kind, progress) in [("attachment", 1.5), ("image", -0.1)] {
        let bad = json!({"type": kind, "id": "p1",
                         "attachment": {"progress": progress}});
        let mut state = with_message(json!([]));
        assert!(apply(
            &mut state,
            "part.added",
            json!({"messageId": "m1", "part": bad})
        )
        .is_err());
        assert!(apply(
            &mut state,
            "message.created",
            json!({"message": {"id": "m2", "role": "user", "parts": [bad]}})
        )
        .is_err());
        assert!(state.messages.get("m1").unwrap().parts.is_empty());
        assert!(!state.messages.contains("m2"));
    }
}

fn nested_steps(depth: usize) -> Value {
    let mut item = json!({"id": "leaf", "title": "t", "status": "pending"});
    for _ in 1..depth {
        item = json!({"id": "n", "title": "t", "status": "pending", "items": [item]});
    }
    json!({"type": "steps", "id": "p1", "variant": "task", "items": [item]})
}

#[test]
fn step_nesting_is_bounded() {
    let mut state = with_message(json!([nested_steps(MAX_STEP_DEPTH)]));
    let err = apply(
        &mut state,
        "part.updated",
        json!({"messageId": "m1", "partId": "p1",
               "part": nested_steps(MAX_STEP_DEPTH + 1)}),
    )
    .unwrap_err();
    assert!(matches!(err, ProtocolError::InvalidEvent { .. }));
}
