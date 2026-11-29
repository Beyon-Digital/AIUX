#!/usr/bin/env python3
"""Generate conformance/fixtures/*.json for Phase 1.

One-shot authoring tool: emits canonical fixture files per plan §17.
Run from the repo root:  python3 tools/gen_fixtures.py
Then:  cargo run -p aiux-conformance -- bless conformance/fixtures conformance/expected
"""

import json
import os
import copy

FIXTURES = os.path.join(os.path.dirname(__file__), "..", "conformance", "fixtures")
SID = "s1"


def payload(p, version):
    return {"protocolVersion": version, **p}


def ev(seq, kind, p, name, version="0.1"):
    return {
        "eventId": f"{name}-{seq}",
        "sessionId": SID,
        "sequence": seq,
        "timestamp": f"2026-01-01T00:{seq // 60:02d}:{seq % 60:02d}Z",
        "type": kind,
        "protocolVersion": version,
        "payload": payload(p, version),
    }


def session_created(title):
    return ("session.created", {
        "session": {"id": SID, "title": title, "createdAt": "2026-01-01T00:00:00Z"}
    })


def run_started(run_id="r1", extra=None):
    run = {"id": run_id, "status": "running", "startedAt": "2026-01-01T00:00:01Z"}
    if extra:
        run.update(extra)
    return ("run.started", {"run": run})


def user_msg(msg_id="m-user", text="Hi"):
    return ("message.created", {
        "message": {"id": msg_id, "role": "user",
                    "parts": [{"type": "text", "id": f"{msg_id}-p0", "text": text}]}
    })


def assistant_msg(msg_id="m1"):
    return ("message.created", {
        "message": {"id": msg_id, "role": "assistant", "status": "streaming"}
    })


def write(name, events, version="0.1"):
    doc = {"name": name, "protocolVersion": version, "events": events}
    path = os.path.join(FIXTURES, f"{name}.json")
    with open(path, "w") as f:
        json.dump(doc, f, indent=2, sort_keys=True)
        f.write("\n")
    print(f"wrote {name}.json ({len(events)} events)")


def build_all():
    name = "basic-response"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Basic response"),
        run_started(),
        user_msg(text="What is the answer?"),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1",
                                 "text": "The answer is 42."}}),
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r1", "result": {"ok": True}}),
    ])])

    name = "streaming-response"
    deltas = ["Hello, ", "stream", "ing ", "world", "!"]
    kinds = [
        session_created("Streaming response"),
        run_started(),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1", "text": ""}}),
    ]
    kinds += [("text.delta", {"messageId": "m1", "partId": "p1", "delta": d})
              for d in deltas]
    kinds += [
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r1"}),
    ]
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(kinds)])

    name = "markdown-code"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Markdown + code"),
        run_started(),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "markdown", "id": "p1",
                                 "markdown": "# Result\n\nHere is "}}),
        ("text.delta", {"messageId": "m1", "partId": "p1",
                        "delta": "the snippet:"}),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "code", "id": "p2",
                                 "language": "rust",
                                 "code": "fn main() {}"}}),
        ("part.updated", {"messageId": "m1", "partId": "p2",
                          "part": {"type": "code", "id": "p2",
                                   "language": "rust",
                                   "code": "fn main() { println!(\"hi\"); }"}}),
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r1"}),
    ])])

    tool_started = ("tool.started", {"tool": {"id": "t1", "name": "search",
                                              "status": "running",
                                              "input": {"q": "aiux spec"}}})
    progress1 = ("tool.progress", {"toolId": "t1", "progress": {
        "current": 1, "total": 4, "label": "querying"}})
    progress2 = ("tool.progress", {"toolId": "t1", "progress": {
        "current": 3, "total": 4, "label": "ranking"}})

    name = "tool-started"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Tool started"), run_started(),
         tool_started])])

    name = "tool-progress"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Tool progress"), run_started(),
         tool_started, progress1, progress2])])

    name = "tool-success"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Tool success"), run_started(),
         tool_started, progress1, progress2,
         ("tool.completed", {"toolId": "t1",
                             "result": {"hits": 3},
                             }),
         ("run.completed", {"runId": "r1"})])])

    name = "tool-failure"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Tool failure"), run_started(),
         tool_started, progress1,
         ("tool.failed", {"toolId": "t1", "error": {
             "code": "TIMEOUT",
             "message": "search backend timed out after 30s",
             "retryable": True}}),
         ("run.failed", {"runId": "r1", "error": {
             "code": "TOOL_FAILURE", "message": "search failed"}})])])

    approval_requested = ("approval.requested", {"approval": {
        "id": "a1",
        "prompt": "Delete 12 stale branches?",
        "description": "Git cleanup action",
        "status": "requested",
        "action": {"id": "git.prune", "payload": {"count": 12}},
        "expiresAt": "2026-01-01T01:00:00Z"}})

    name = "approval-requested"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Approval requested"), run_started(),
         approval_requested])])

    name = "approval-rejected"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Approval rejected"), run_started(),
         approval_requested,
         ("approval.resolved", {"approvalId": "a1", "resolution": {
             "decision": "rejected", "resolvedBy": "user",
             "note": "too risky",
             "resolvedAt": "2026-01-01T00:10:00Z"}}),
         ("run.completed", {"runId": "r1", "result": {"applied": False}})])])

    name = "approval-accepted"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(
        [session_created("Approval accepted"), run_started(),
         approval_requested,
         ("approval.resolved", {"approvalId": "a1", "resolution": {
             "decision": "approved", "resolvedBy": "user",
             "resolvedAt": "2026-01-01T00:09:00Z"}}),
         ("approval.resolved", {"approvalId": "a1", "resolution": {
             "decision": "executed", "resolvedBy": "host",
             "resolvedAt": "2026-01-01T00:09:30Z"}}),
         ("run.completed", {"runId": "r1", "result": {"pruned": 12}})])])

    name = "artifact-update"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Artifact update"),
        run_started(),
        ("artifact.created", {"artifact": {
            "id": "art-1", "kind": "code", "title": "lib.rs",
            "revision": 0, "content": "pub fn a() {}"}}),
        ("artifact.updated", {"artifactId": "art-1",
                              "content": "pub fn a() {}\npub fn b() {}"}),
        ("artifact.updated", {"artifactId": "art-1",
                              "title": "lib.rs (v2)",
                              "metadata": {"format": "rustfmt"}}),
        ("run.completed", {"runId": "r1"}),
    ])])

    name = "attachment"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Attachment"),
        run_started(),
        ("message.created", {"message": {
            "id": "m-u", "role": "user",
            "parts": [
                {"type": "text", "id": "p0", "text": "See the spec:"},
                {"type": "attachment", "id": "p1", "attachment": {
                    "id": "file-1", "name": "aiux-spec.pdf",
                    "mimeType": "application/pdf",
                    "uri": "aiux://files/file-1",
                    "sizeBytes": 20480}},
            ]}}),
        ("run.completed", {"runId": "r1"}),
    ])])

    name = "citation"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Citation"),
        run_started(),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1",
                                 "text": "Per the plan, Phase 1 ships the core."}}),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "citation", "id": "p2", "citation": {
                            "id": "c1", "title": "AIUX Plan §1",
                            "uri": "https://docs.beyondigital.in/aiux/plan",
                            "snippet": "Protocol v1 + Rust core",
                            "source": "docs-index"}}}),
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r1"}),
    ])])

    name = "context-injection"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        ("session.created", {"session": {
            "id": SID, "title": "Context injection",
            "context": [
                {"id": "ctx-1", "kind": "file", "label": "Cargo.toml",
                 "uri": "aiux://files/cargo-toml"},
                {"id": "ctx-2", "kind": "issue", "label": "AIUX-7",
                 "data": {"priority": "high"}},
            ]}}),
        ("run.started", {"run": {"id": "r1", "status": "running"},
                         "context": [
                             {"id": "ctx-3", "kind": "url",
                              "label": "Design doc",
                              "uri": "https://docs.beyondigital.in/aiux"}]}),
        ("run.completed", {"runId": "r1"}),
    ])])

    name = "retry"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Retry"),
        run_started("r1"),
        ("run.failed", {"runId": "r1", "error": {
            "code": "UPSTREAM_503", "message": "backend unavailable",
            "retryable": True}}),
        ("run.started", {"run": {
            "id": "r2", "status": "running", "retryOf": "r1",
            "startedAt": "2026-01-01T00:00:30Z"}}),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1",
                                 "text": "Retry succeeded."}}),
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r2", "result": {"attempt": 2}}),
    ])])

    name = "cancel"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Cancel"),
        run_started(),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1",
                                 "text": "Partial answ"}}),
        ("run.cancelled", {"runId": "r1", "reason": "user pressed stop"}),
        ("message.updated", {"messageId": "m1", "status": "cancelled"}),
    ])])

    # Network reconnect: stream stalls, reconnect replays the last acked event
    # (duplicate eventId), then delivers queued events out of order.
    name = "network-reconnect"
    kinds = [
        session_created("Network reconnect"),
        run_started(),
        assistant_msg(),
        ("text.delta", {"messageId": "m1", "partId": "p1", "delta": "Hel"}),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1", "text": ""}}),
        ("text.delta", {"messageId": "m1", "partId": "p1", "delta": "lo"}),
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r1"}),
    ]
    # NOTE seq order validity: part.added (seq 4) must precede its deltas
    # (seqs 3, 5) in sequence order — swap so seq application order is legal.
    kinds[3], kinds[4] = kinds[4], kinds[3]
    events = [ev(i, k, p, name) for i, (k, p) in enumerate(kinds)]
    # Delivery order after reconnect: 0,1,2, dup(2), 5, 4, 3, 6, 7
    order = [0, 1, 2, 2, 5, 4, 3, 6, 7]
    write(name, [copy.deepcopy(events[i]) for i in order])

    # Duplicate events: literal replays inline.
    name = "duplicate-events"
    kinds = [
        session_created("Duplicate events"),
        run_started(),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1", "text": "Hi"}}),
        ("message.updated", {"messageId": "m1", "status": "complete"}),
        ("run.completed", {"runId": "r1"}),
    ]
    events = [ev(i, k, p, name) for i, (k, p) in enumerate(kinds)]
    order = [0, 1, 1, 2, 3, 2, 3, 4, 5, 0, 4, 5]
    write(name, [copy.deepcopy(events[i]) for i in order])

    # Out-of-order delivery — shuffled delivery order, unique sequences.
    name = "out-of-order-events"
    kinds = [
        session_created("Out of order"),
        run_started(),
        assistant_msg(),
        ("part.added", {"messageId": "m1",
                        "part": {"type": "text", "id": "p1", "text": "Hel"}}),
        ("text.delta", {"messageId": "m1", "partId": "p1", "delta": "lo"}),
        ("tool.started", {"tool": {"id": "t1", "name": "lookup",
                                   "status": "running"}}),
        ("tool.completed", {"toolId": "t1", "result": {"found": True}}),
        ("run.completed", {"runId": "r1"}),
    ]
    events = [ev(i, k, p, name) for i, (k, p) in enumerate(kinds)]
    order = [2, 0, 5, 1, 4, 3, 7, 6]
    write(name, [events[i] for i in order])

    # Large history: 201 messages (alternating user/assistant) — ≥200 per spec.
    name = "large-history"
    kinds = [session_created("Large history"), run_started()]
    for i in range(100):
        kinds.append(("message.created", {"message": {
            "id": f"m-u{i}", "role": "user",
            "parts": [{"type": "text", "id": f"p-u{i}",
                       "text": f"Question {i}"}]}}))
        kinds.append(("message.created", {"message": {
            "id": f"m-a{i}", "role": "assistant", "status": "complete",
            "parts": [{"type": "text", "id": f"p-a{i}",
                       "text": f"Answer {i}"}]}}))
    kinds.append(("run.completed", {"runId": "r1"}))
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(kinds)])

    surface_root = {"type": "surface", "children": [
        {"type": "heading", "level": 1, "text": "Invoice summary"},
        {"type": "stack", "direction": "vertical", "gap": "sm",
         "children": [
             {"type": "keyValue", "items": [
                 {"key": "Total", "value": "$420.00"},
                 {"key": "Status", "value": "pending"}]},
             {"type": "badge", "text": "Due soon", "tone": "warning"},
         ]},
        {"type": "actions", "children": [
            {"type": "button", "label": "Approve",
             "action": {"id": "invoice.approve", "payload": {"id": "inv-9"}},
             "variant": "primary"},
            {"type": "button", "label": "Decline",
             "action": {"id": "invoice.decline", "payload": {"id": "inv-9"}},
             "variant": "secondary"},
        ]},
    ]}

    name = "surface-created"
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Surface created"),
        run_started(),
        ("message.created", {"message": {
            "id": "m1", "role": "assistant", "status": "complete"}}),
        ("surface.created", {"surface": {
            "id": "sf-1", "name": "invoice-card",
            "revision": 0, "root": surface_root}}),
        ("part.added", {"messageId": "m1", "part": {
            "type": "surface", "id": "p1", "surfaceId": "sf-1"}}),
        ("run.completed", {"runId": "r1"}),
    ])])

    name = "surface-updated"
    updated_root = {"type": "surface", "children": [
        {"type": "heading", "level": 1, "text": "Invoice summary"},
        {"type": "status", "text": "Approved", "tone": "success"},
    ]}
    write(name, [ev(i, k, p, name) for i, (k, p) in enumerate([
        session_created("Surface updated"),
        run_started(),
        ("surface.created", {"surface": {
            "id": "sf-1", "name": "invoice-card",
            "revision": 0, "root": surface_root}}),
        ("surface.updated", {"surfaceId": "sf-1", "root": updated_root}),
        ("run.completed", {"runId": "r1"}),
    ])])

    # Phase 6 (ADR 0007): one structured tool result rendered per new
    # construct — tool completes, the assistant surfaces the result
    # semantically as a surface/artifact.

    def tool_flow(name, result, events_tail):
        kinds = [
            session_created(name),
            run_started(),
            ("tool.started", {"tool": {"id": "t1", "name": "query",
                                       "status": "running",
                                       "input": {"q": name}}}),
            ("tool.completed", {"toolId": "t1", "result": result}),
            assistant_msg(),
        ] + events_tail + [
            ("message.updated", {"messageId": "m1", "status": "complete"}),
            ("run.completed", {"runId": "r1"}),
        ]
        write(name, [ev(i, k, p, name) for i, (k, p) in enumerate(kinds)])

    # form + field + input/textarea/select/checkbox/radio + validation states
    form_root = {"type": "surface", "children": [
        {"type": "form", "submitLabel": "Update profile",
         "submit": {"id": "profile.update"},
         "children": [
             {"type": "field", "label": "Full name", "required": True,
              "helperText": "As it appears on your ID",
              "children": [
                  {"type": "input", "name": "fullName",
                   "inputType": "text", "required": True,
                   "placeholder": "Ada Lovelace"}]},
             {"type": "field", "label": "Email",
              "errorText": "Email is required",
              "children": [
                  {"type": "input", "name": "email", "inputType": "email",
                   "required": True}]},
             {"type": "field", "label": "Bio",
              "children": [
                  {"type": "textarea", "name": "bio", "rows": 3,
                   "placeholder": "Tell us about yourself"}]},
             {"type": "field", "label": "Role",
              "children": [
                  {"type": "select", "name": "role", "required": True,
                   "value": "engineer",
                   "options": [
                       {"value": "engineer", "label": "Engineer"},
                       {"value": "designer", "label": "Designer"}]}]},
             {"type": "field", "label": "Contact preference",
              "children": [
                  {"type": "radio", "name": "contact", "value": "email",
                   "options": [
                       {"value": "email", "label": "Email"},
                       {"value": "sms", "label": "SMS"}]}]},
             {"type": "checkbox", "name": "newsletter",
              "label": "Subscribe to updates", "checked": False},
         ]},
    ]}
    tool_flow("surface-form",
              {"fields": ["fullName", "email", "bio", "role", "contact"],
               "required": ["fullName", "email", "role"]},
              [("surface.created", {"surface": {
                  "id": "sf-1", "name": "profile-form",
                  "revision": 0, "root": form_root}}),
               ("part.added", {"messageId": "m1", "part": {
                   "type": "surface", "id": "p1", "surfaceId": "sf-1"}})])

    # table: columns + typed cells + row action, keyValue tone, badge icon
    table_root = {"type": "surface", "children": [
        {"type": "table", "caption": "Deploys",
         "columns": [
             {"key": "service", "title": "Service"},
             {"key": "version", "title": "Version"},
             {"key": "status", "title": "Status"},
             {"key": "replicas", "title": "Replicas", "align": "end"},
             {"key": "open", "title": ""}],
         "rows": [
             ["api", {"type": "text", "text": "1.4.2"},
              {"type": "badge", "text": "healthy", "tone": "success"},
              {"type": "number", "value": 3},
              {"type": "action", "label": "Open",
               "action": {"id": "deploy.open", "payload": {"svc": "api"}}}],
             ["worker", {"type": "text", "text": "1.4.0"},
              {"type": "badge", "text": "degraded", "tone": "warning"},
              {"type": "number", "value": 1},
              {"type": "action", "label": "Open",
               "action": {"id": "deploy.open", "payload": {"svc": "worker"}}}],
         ]},
        {"type": "keyValue", "items": [
            {"key": "Cluster", "value": "prod-eu", "tone": "accent"},
            {"key": "Alerts", "value": "1 active", "tone": "warning"}]},
        {"type": "badge", "text": "2 services", "tone": "accent",
         "icon": "server"},
    ]}
    tool_flow("surface-table",
              {"rows": 2, "degraded": ["worker"]},
              [("surface.created", {"surface": {
                  "id": "sf-1", "name": "deploy-table",
                  "revision": 0, "root": table_root}}),
               ("part.added", {"messageId": "m1", "part": {
                   "type": "surface", "id": "p1", "surfaceId": "sf-1"}})])

    # list + listItem (icon/subtitle/action) + menu
    list_root = {"type": "surface", "children": [
        {"type": "list", "children": [
            {"type": "listItem", "title": "Quarterly report",
             "subtitle": "Q3 revenue summary", "icon": "document",
             "action": {"id": "doc.open", "payload": {"doc": "q3"}}},
            {"type": "listItem", "title": "Onboarding guide",
             "subtitle": "New hire checklist", "icon": "checklist"},
            {"type": "listItem", "title": "Archive",
             "icon": "folder",
             "children": [
                 {"type": "badge", "text": "12 items", "tone": "muted"}]},
        ]},
        {"type": "actions", "children": [
            {"type": "button", "label": "New document",
             "action": {"id": "doc.create"}, "variant": "primary"},
            {"type": "menu", "label": "More", "items": [
                {"label": "Import",
                 "action": {"id": "doc.import"}},
                {"label": "Export",
                 "action": {"id": "doc.export"}}]},
        ]},
    ]}
    tool_flow("surface-list",
              {"documents": ["quarterly-report", "onboarding-guide",
                             "archive"]},
              [("surface.created", {"surface": {
                  "id": "sf-1", "name": "doc-list",
                  "revision": 0, "root": list_root}}),
               ("part.added", {"messageId": "m1", "part": {
                   "type": "surface", "id": "p1", "surfaceId": "sf-1"}})])

    # custom node + graceful host-registry contract
    custom_root = {"type": "surface", "children": [
        {"type": "heading", "level": 2, "text": "Pipeline metrics"},
        {"type": "custom", "kind": "beyondigital.throughput-chart",
         "props": {"series": ["eu", "us"], "window": "24h"}},
        {"type": "custom", "kind": "beyondigital.log-tail",
         "props": {"lines": 20},
         "children": [
             {"type": "text", "text": "Streaming worker logs",
              "variant": "muted"}]},
    ]}
    tool_flow("surface-custom",
              {"chart": "throughput", "tail": "worker"},
              [("surface.created", {"surface": {
                  "id": "sf-1", "name": "metrics-custom",
                  "revision": 0, "root": custom_root}}),
               ("part.added", {"messageId": "m1", "part": {
                   "type": "surface", "id": "p1", "surfaceId": "sf-1"}})])

    # artifact.preview + artifact workspace contract (+ patch via updated)
    preview_surface = {"id": "sd-preview", "root": {
        "type": "surface", "children": [
            {"type": "keyValue", "items": [
                {"key": "Rows", "value": "1,240"},
                {"key": "Errors", "value": "0", "tone": "success"}]}]}}
    workspace_surface = {"id": "sd-workspace", "root": {
        "type": "surface", "children": [
            {"type": "table",
             "columns": [{"key": "row", "title": "Row"},
                         {"key": "count", "title": "Count", "align": "end"}],
             "rows": [["eu-1", {"type": "number", "value": 620}],
                      ["us-1", {"type": "number", "value": 620}]]},
            {"type": "actions", "children": [
                {"type": "button", "label": "Export CSV",
                 "action": {"id": "report.export", "payload": {"fmt": "csv"}},
                 "variant": "secondary"}]}]}}
    tool_flow("artifact-workspace",
              {"report": "ingest-q3", "rows": 1240},
              [("artifact.created", {"artifact": {
                  "id": "art-1", "kind": "report",
                  "title": "Ingest report Q3", "revision": 0,
                  "preview": {"summary": "1,240 rows ingested, 0 errors",
                              "surface": preview_surface},
                  "workspace": {"mode": "detail",
                                "surface": workspace_surface,
                                "lazy": True}}}),
               ("part.added", {"messageId": "m1", "part": {
                   "type": "artifact", "id": "p1", "artifactId": "art-1"}}),
               ("artifact.updated", {"artifactId": "art-1",
                                     "title": "Ingest report Q3 (final)",
                                     "preview": {
                                         "summary": "1,240 rows, clean run"}})])


def write_v2(name, title, kinds):
    """A Protocol 0.2 fixture: session + run, then `kinds`, in order."""
    kinds = [session_created(title), run_started()] + kinds
    write(name, [ev(i, k, p, name, "0.2") for i, (k, p) in enumerate(kinds)],
          "0.2")


def added(part):
    return ("part.added", {"messageId": "m1", "part": part})


def updated(part):
    return ("part.updated", {"messageId": "m1", "partId": part["id"],
                             "part": part})


def delta(part_id, text):
    return ("text.delta", {"messageId": "m1", "partId": part_id,
                           "delta": text})


COMPLETE = [
    ("message.updated", {"messageId": "m1", "status": "complete"}),
    ("run.completed", {"runId": "r1"}),
]


# Protocol 0.2 (ADR 0008). The fixtures above stay on 0.1 on purpose: they
# prove a 0.2 core still replays 0.1 streams.
def build_v2():
    write_v2("reasoning-stream", "Reasoning stream", [
        assistant_msg(),
        added({"type": "reasoning", "id": "p1", "text": "",
               "state": "streaming"}),
        delta("p1", "Compare both "),
        delta("p1", "options."),
        updated({"type": "reasoning", "id": "p1",
                 "text": "Compare both options.", "state": "done",
                 "durationMs": 2400}),
        added({"type": "text", "id": "p2", "text": "Use the first."}),
    ] + COMPLETE)

    def step(step_id, title, status, **extra):
        return {"id": step_id, "title": title, "status": status, **extra}

    plan = {"type": "steps", "id": "p-plan", "variant": "plan",
            "title": "Ship the release", "description": "Three stages",
            "status": "running",
            "items": [step("s1", "Build", "complete", detail="All targets"),
                      step("s2", "Publish", "running")]}
    write_v2("steps-variants", "Steps variants", [
        assistant_msg(),
        added({"type": "steps", "id": "p-cot", "variant": "chainOfThought",
               "status": "complete",
               "items": [step("c1", "Search the docs", "complete",
                              results=["docs.rs", "crates.io"])]}),
        added(plan),
        added({"type": "steps", "id": "p-task", "variant": "task",
               "title": "Refactor parser", "status": "error",
               "items": [step("t1", "Find call sites", "complete",
                              icon="search",
                              files=["src/lib.rs", "src/parse.rs"]),
                         step("t2", "Edit file", "error", icon="file")]}),
        added({"type": "steps", "id": "p-queue", "variant": "queue",
               "items": [step("q1", "Write tests", "complete",
                              detail="Reducer first"),
                         step("q2", "Update docs", "pending")]}),
        added({"type": "steps", "id": "p-sub", "variant": "subagent",
               "title": "Researcher", "status": "complete",
               "model": "example-small", "durationMs": 5100,
               "task": "Find prior art", "tools": ["search", "fetch"],
               "output": "Two candidates found.",
               "items": [step("a1", "Search", "complete", items=[
                   step("a1a", "Fetch result", "complete")])]}),
        updated({**plan, "status": "complete",
                 "items": [plan["items"][0],
                           step("s2", "Publish", "complete")]}),
    ] + COMPLETE)

    write_v2("checkpoint-suggestions", "Checkpoint and suggestions", [
        assistant_msg(),
        added({"type": "checkpoint", "id": "p1",
               "label": "Before schema change"}),
        added({"type": "suggestions", "id": "p2", "items": [
            {"id": "sg-1", "label": "Explain",
             "prompt": "Explain the change in detail"},
            {"id": "sg-2", "label": "Add tests"}]}),
    ] + COMPLETE)

    write_v2("file-tree-stack-trace", "File tree and stack trace", [
        assistant_msg(),
        added({"type": "fileTree", "id": "p1",
               "selectedPath": "src/main.ts",
               "entries": [
                   {"path": "src", "kind": "folder"},
                   {"path": "src/main.ts", "kind": "file"},
                   {"path": "package.json", "kind": "file"}]}),
        added({"type": "stackTrace", "id": "p2", "errorType": "TypeError",
               "message": "Cannot read properties of undefined",
               "raw": "TypeError: Cannot read properties of undefined",
               "frames": [
                   {"functionName": "main", "file": "src/main.ts",
                    "line": 12, "column": 5},
                   {"functionName": "run", "file": "node:internal/run",
                    "line": 90, "internal": True}]}),
    ] + COMPLETE)

    write_v2("terminal-stream", "Terminal stream", [
        assistant_msg(),
        added({"type": "terminal", "id": "p1", "command": "cargo test",
               "output": "", "status": "running"}),
        delta("p1", "running 2 tests\n"),
        delta("p1", "\u001b[32mok\u001b[0m\n"),
        updated({"type": "terminal", "id": "p1", "command": "cargo test",
                 "output": "running 2 tests\n\u001b[32mok\u001b[0m\n",
                 "status": "done", "exitCode": 0}),
        added({"type": "terminal", "id": "p2", "output": "killed",
               "status": "error", "exitCode": -1}),
    ] + COMPLETE)

    write_v2("test-results", "Test results", [
        assistant_msg(),
        added({"type": "testResults", "id": "p1", "durationMs": 310,
               "suites": [{"name": "reducer", "tests": [
                   {"name": "appends deltas", "status": "passed",
                    "durationMs": 4},
                   {"name": "rejects gaps", "status": "failed",
                    "durationMs": 9, "errorMessage": "expected error",
                    "errorStack": "at reducer.rs:42"},
                   {"name": "restores", "status": "skipped"},
                   {"name": "streams", "status": "running"}]}]}),
    ] + COMPLETE)

    write_v2("tool-input-progress", "Tool input progress", [
        ("tool.started", {"tool": {"id": "t1", "name": "search",
                                   "status": "running"}}),
        ("tool.progress", {"toolId": "t1", "input": {"q": "aiux"}}),
        ("tool.progress", {"toolId": "t1", "progress": {
            "current": 1, "total": 2, "label": "querying"}}),
        ("tool.progress", {"toolId": "t1",
                           "progress": {"current": 2, "total": 2},
                           "input": {"q": "aiux protocol", "limit": 5}}),
        ("tool.progress", {"toolId": "t1", "input": {
            "q": "aiux protocol 0.2", "limit": 5}}),
        ("tool.completed", {"toolId": "t1", "result": {"hits": 5}}),
        ("run.completed", {"runId": "r1"}),
    ])

    write_v2("run-usage", "Run usage", [
        ("run.completed", {"runId": "r1", "usage": {
            "inputTokens": 1200, "outputTokens": 340, "reasoningTokens": 90,
            "cachedTokens": 800, "totalTokens": 1540, "maxTokens": 200000,
            "costUsd": 0.0125, "modelId": "example-large"}}),
    ])

    def upload(part_id, **attachment):
        return {"type": "attachment", "id": part_id,
                "attachment": {"name": f"{part_id}.pdf", **attachment}}

    write_v2("attachment-upload", "Attachment upload", [
        ("message.created", {"message": {
            "id": "m1", "role": "user",
            "parts": [
                upload("p1", state="idle"),
                upload("p2", state="uploading", progress=0.25),
                upload("p3", state="processing", progress=1.0),
                upload("p4", state="error", errorText="File is too large"),
                {"type": "image", "id": "p5", "attachment": {
                    "name": "shot.png", "mimeType": "image/png",
                    "state": "uploading", "progress": 0.0}},
            ]}}),
        updated(upload("p2", state="done", progress=1.0,
                       uri="aiux://files/p2")),
        ("run.completed", {"runId": "r1"}),
    ])


if __name__ == "__main__":
    os.makedirs(FIXTURES, exist_ok=True)
    build_all()
    build_v2()
