//! Surface Schema v1 validation (plan §6, §23).
//!
//! Two stages:
//! 1. `validate_raw` — walks the raw JSON before typed deserialization and
//!    rejects any key outside the closed schema (no absolute positioning,
//!    pixel values, transforms, or smuggled properties).
//! 2. `validate` — semantic rules on the typed tree (root must be `surface`,
//!    `actions` children are `button`/`menu`, field constraints, depth/size
//!    bounds).

use serde_json::Value;

use crate::node::{
    Action, MenuItem, SelectOption, SurfaceDescriptor, SurfaceNode, SurfaceTree, TableCell,
    TypedTableCell,
};

/// Maximum nesting depth of a surface tree.
pub const MAX_DEPTH: usize = 64;
/// Maximum total nodes in a surface tree.
pub const MAX_NODES: usize = 4096;
/// Maximum total elements across all free-form payloads (`custom` `props`
/// and action `payload`s) in a surface tree — a separate budget from the
/// node count so ordinary node properties never compete with it.
pub const MAX_PAYLOAD_ELEMS: usize = 4096;
/// Maximum total entries across schema-defined collections (table rows and
/// cells, headers, columns, `keyValue`/`menu` items, select/radio options)
/// in a surface tree — these live inside single nodes, so they need a
/// bound of their own, separate from both nodes and free-form payloads.
pub const MAX_ELEMENTS: usize = 4096;

/// A surface validation failure. `detail` is human-readable and safe to
/// surface in logs/UI.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SurfaceError {
    /// Validation failure detail.
    pub detail: String,
}

impl SurfaceError {
    fn new(detail: impl Into<String>) -> Self {
        Self {
            detail: detail.into(),
        }
    }
}

impl std::fmt::Display for SurfaceError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "invalid surface: {}", self.detail)
    }
}

impl std::error::Error for SurfaceError {}

/// Keys allowed on every node object regardless of `type`.
const COMMON_KEYS: &[&str] = &[
    "type",
    "gap",
    "padding",
    "radius",
    "alignment",
    "distribution",
];

/// Allowed keys per node `type` (in addition to COMMON_KEYS).
fn allowed_keys(kind: &str) -> Option<&'static [&'static str]> {
    Some(match kind {
        "surface" | "row" | "actions" => &["children"],
        "card" => &["children", "title"],
        "stack" => &["children", "direction"],
        "grid" => &["children", "columns"],
        "heading" => &["text", "level"],
        "text" => &["text", "variant"],
        "markdown" => &["markdown"],
        "code" => &["code", "language"],
        "icon" => &["name", "size"],
        "image" => &["src", "alt", "size"],
        "badge" => &["text", "tone", "icon"],
        "divider" => &[],
        "spacer" => &["size"],
        "keyValue" => &["items"],
        "list" => &["children", "ordered", "plain"],
        "listItem" => &["title", "subtitle", "icon", "avatar", "action", "children"],
        "table" => &["headers", "columns", "rows", "caption"],
        "button" => &["label", "action", "variant", "disabled"],
        "menu" => &["label", "items"],
        "progress" => &["value", "max", "label"],
        "status" => &["text", "tone"],
        "input" => &[
            "name",
            "label",
            "placeholder",
            "value",
            "inputType",
            "required",
            "disabled",
            "errorText",
        ],
        "textarea" => &[
            "name",
            "label",
            "placeholder",
            "value",
            "rows",
            "required",
            "disabled",
            "errorText",
        ],
        "select" => &[
            "name",
            "label",
            "options",
            "value",
            "placeholder",
            "required",
            "disabled",
            "errorText",
        ],
        "checkbox" => &[
            "name",
            "label",
            "checked",
            "required",
            "disabled",
            "errorText",
        ],
        "radio" => &[
            "name",
            "label",
            "options",
            "value",
            "required",
            "disabled",
            "errorText",
        ],
        "field" => &[
            "children",
            "label",
            "helperText",
            "required",
            "disabled",
            "errorText",
        ],
        "form" => &["children", "submit", "submitLabel", "disabled"],
        "custom" => &["kind", "props", "children"],
        _ => return None,
    })
}

/// Validate a raw surface-node JSON value before typed deserialization.
/// Rejects unknown node types and unknown keys (anything outside the schema).
pub fn validate_raw(value: &Value) -> Result<(), SurfaceError> {
    let mut count = 0usize;
    let mut payload = 0usize;
    let mut elems = 0usize;
    validate_raw_node(value, 0, &mut count, &mut payload, &mut elems)
}

fn validate_raw_node(
    value: &Value,
    depth: usize,
    count: &mut usize,
    payload: &mut usize,
    elems: &mut usize,
) -> Result<(), SurfaceError> {
    if depth > MAX_DEPTH {
        return Err(SurfaceError::new(format!("nesting exceeds {MAX_DEPTH}")));
    }
    *count += 1;
    if *count > MAX_NODES {
        return Err(SurfaceError::new(format!("more than {MAX_NODES} nodes")));
    }
    let obj = value
        .as_object()
        .ok_or_else(|| SurfaceError::new("node must be an object"))?;
    let kind = obj
        .get("type")
        .and_then(Value::as_str)
        .ok_or_else(|| SurfaceError::new("node missing \"type\""))?;
    let keys = allowed_keys(kind)
        .ok_or_else(|| SurfaceError::new(format!("unknown node type \"{kind}\"")))?;
    for key in obj.keys() {
        if COMMON_KEYS.contains(&key.as_str()) || keys.contains(&key.as_str()) {
            continue;
        }
        return Err(SurfaceError::new(format!(
            "key \"{key}\" not allowed on \"{kind}\" node"
        )));
    }
    // Free-form payloads (`custom` `props` and action `payload`s —
    // including actions nested in menu items and table cells) share a
    // budget of their own; ordinary node properties are not charged (§23).
    // Schema-defined collections (rows/cells, items, options, …) count
    // against a separate element budget — a single node must not carry an
    // unbounded array.
    for (key, val) in obj {
        match key.as_str() {
            "props" if kind == "custom" => budget_json(val, depth, payload)?,
            "action" | "submit" => budget_action(val, depth, payload)?,
            "headers" | "columns" | "options" => {
                budget_elems(val.as_array().map_or(0, Vec::len), elems)?;
            }
            "rows" => {
                if let Some(rows) = val.as_array() {
                    budget_elems(rows.len(), elems)?;
                    for row in rows {
                        let cells: &[Value] = match row.as_array() {
                            Some(cells) => cells,
                            None => std::slice::from_ref(row),
                        };
                        budget_elems(cells.len(), elems)?;
                        for cell in cells {
                            if let Some(action) = cell.get("action") {
                                budget_action(action, depth + 1, payload)?;
                            }
                        }
                    }
                }
            }
            "items" => {
                if let Some(items) = val.as_array() {
                    budget_elems(items.len(), elems)?;
                    for item in items {
                        if let Some(action) = item.get("action") {
                            budget_action(action, depth + 1, payload)?;
                        }
                    }
                }
            }
            _ => {}
        }
    }
    if let Some(children) = obj.get("children") {
        let arr = children
            .as_array()
            .ok_or_else(|| SurfaceError::new("\"children\" must be an array"))?;
        for child in arr {
            validate_raw_node(child, depth + 1, count, payload, elems)?;
        }
    }
    Ok(())
}

/// Charge `n` entries of a schema-defined collection (table rows/cells,
/// `keyValue`/`menu` items, options) against the element budget.
fn budget_elems(n: usize, elems: &mut usize) -> Result<(), SurfaceError> {
    *elems += n;
    if *elems > MAX_ELEMENTS {
        return Err(SurfaceError::new(format!(
            "more than {MAX_ELEMENTS} collection elements"
        )));
    }
    Ok(())
}

/// Budget every value on an action object except the schema-fixed `id` —
/// the free-form `payload` (and any unknown extras dropped at typed
/// parsing) share the payload budget.
fn budget_action(action: &Value, depth: usize, payload: &mut usize) -> Result<(), SurfaceError> {
    if let Some(map) = action.as_object() {
        for (key, val) in map {
            if key != "id" {
                budget_json(val, depth, payload)?;
            }
        }
    }
    Ok(())
}

/// Count an arbitrary JSON value (a `custom` `props` map or an action
/// `payload`) against the payload budget — free-form data must not smuggle
/// unbounded trees past the surface limits.
fn budget_json(value: &Value, depth: usize, payload: &mut usize) -> Result<(), SurfaceError> {
    if depth > MAX_DEPTH {
        return Err(SurfaceError::new(format!("nesting exceeds {MAX_DEPTH}")));
    }
    *payload += 1;
    if *payload > MAX_PAYLOAD_ELEMS {
        return Err(SurfaceError::new(format!(
            "more than {MAX_PAYLOAD_ELEMS} free-form payload elements"
        )));
    }
    match value {
        Value::Array(items) => {
            for item in items {
                budget_json(item, depth + 1, payload)?;
            }
        }
        Value::Object(map) => {
            for item in map.values() {
                budget_json(item, depth + 1, payload)?;
            }
        }
        _ => {}
    }
    Ok(())
}

/// Budget one free-form `Map<String, Value>` payload (typed `custom`
/// `props` or an action `payload`).
fn budget_map(
    map: &serde_json::Map<String, Value>,
    depth: usize,
    payload: &mut usize,
) -> Result<(), SurfaceError> {
    *payload += 1;
    if *payload > MAX_PAYLOAD_ELEMS {
        return Err(SurfaceError::new(format!(
            "more than {MAX_PAYLOAD_ELEMS} free-form payload elements"
        )));
    }
    for value in map.values() {
        budget_json(value, depth + 1, payload)?;
    }
    Ok(())
}

/// Validate a typed surface tree.
pub fn validate(tree: &SurfaceTree) -> Result<(), SurfaceError> {
    if tree.id.is_empty() {
        return Err(SurfaceError::new("surface id must be non-empty"));
    }
    if !matches!(tree.root, SurfaceNode::Surface { .. }) {
        return Err(SurfaceError::new("root node must be \"surface\""));
    }
    let mut count = 0usize;
    let mut payload = 0usize;
    let mut elems = 0usize;
    validate_node(
        &tree.root,
        0,
        Ctx::ROOT,
        &mut count,
        &mut payload,
        &mut elems,
    )
}

/// Validate an inline surface descriptor (`artifact.preview`/`.workspace`).
/// The descriptor's `root` must be a `surface` node and is held to the same
/// rules as a session surface's root (ADR 0007).
pub fn validate_descriptor(descriptor: &SurfaceDescriptor) -> Result<(), SurfaceError> {
    if descriptor.id.is_empty() {
        return Err(SurfaceError::new("surface descriptor id must be non-empty"));
    }
    if !matches!(descriptor.root, SurfaceNode::Surface { .. }) {
        return Err(SurfaceError::new(
            "surface descriptor root node must be \"surface\"",
        ));
    }
    let mut count = 0usize;
    let mut payload = 0usize;
    let mut elems = 0usize;
    validate_node(
        &descriptor.root,
        0,
        Ctx::ROOT,
        &mut count,
        &mut payload,
        &mut elems,
    )
}

/// Per-node validation context carried down the tree.
#[derive(Debug, Clone, Copy)]
struct Ctx {
    /// Inside an `actions` container (children constrained to button/menu).
    inside_actions: bool,
    /// Inside a `form` (forms may not nest).
    inside_form: bool,
    /// Direct child of a `list` (the only position a `listItem` may occupy).
    parent_is_list: bool,
}

impl Ctx {
    const ROOT: Self = Self {
        inside_actions: false,
        inside_form: false,
        parent_is_list: false,
    };
}

fn validate_node(
    node: &SurfaceNode,
    depth: usize,
    ctx: Ctx,
    count: &mut usize,
    payload: &mut usize,
    elems: &mut usize,
) -> Result<(), SurfaceError> {
    if depth > MAX_DEPTH {
        return Err(SurfaceError::new(format!("nesting exceeds {MAX_DEPTH}")));
    }
    *count += 1;
    if *count > MAX_NODES {
        return Err(SurfaceError::new(format!("more than {MAX_NODES} nodes")));
    }
    match node {
        SurfaceNode::Surface { .. } if depth > 0 => {
            return Err(SurfaceError::new("\"surface\" may only appear at the root"));
        }
        SurfaceNode::Grid { columns, .. } if *columns == 0 => {
            return Err(SurfaceError::new("grid columns must be >= 1"));
        }
        SurfaceNode::Heading { level, .. } if level.is_some_and(|l| !(1..=6).contains(&l)) => {
            return Err(SurfaceError::new("heading level must be 1..=6"));
        }
        SurfaceNode::Icon { name, .. } if name.is_empty() => {
            return Err(SurfaceError::new("icon name must be non-empty"));
        }
        SurfaceNode::Image { src, .. } if src.is_empty() => {
            return Err(SurfaceError::new("image src must be non-empty"));
        }
        SurfaceNode::KeyValue { items, .. } => {
            budget_elems(items.len(), elems)?;
            for item in items {
                if item.key.is_empty() {
                    return Err(SurfaceError::new("keyValue keys must be non-empty"));
                }
            }
        }
        SurfaceNode::Table {
            headers,
            columns,
            rows,
            ..
        } => {
            let effective = if !headers.is_empty() {
                headers.len()
            } else {
                columns.len()
            };
            if effective == 0 {
                return Err(SurfaceError::new("table requires headers or columns"));
            }
            if !headers.is_empty() && !columns.is_empty() && headers.len() != columns.len() {
                return Err(SurfaceError::new(
                    "table headers and columns must agree in length",
                ));
            }
            let mut keys = std::collections::BTreeSet::new();
            for col in columns {
                if col.key.is_empty() {
                    return Err(SurfaceError::new("table column keys must be non-empty"));
                }
                if !keys.insert(&col.key) {
                    return Err(SurfaceError::new(format!(
                        "duplicate table column key \"{}\"",
                        col.key
                    )));
                }
            }
            budget_elems(
                headers.len()
                    + columns.len()
                    + rows.len()
                    + rows.iter().map(Vec::len).sum::<usize>(),
                elems,
            )?;
            for (i, row) in rows.iter().enumerate() {
                if row.len() != effective {
                    return Err(SurfaceError::new(format!(
                        "table row {i} has {} cells for {} columns",
                        row.len(),
                        effective
                    )));
                }
                for cell in row {
                    if let TableCell::Typed(TypedTableCell::Action { label, action }) = cell {
                        if label.is_empty() {
                            return Err(SurfaceError::new(
                                "table action cell label must be non-empty",
                            ));
                        }
                        validate_action(action, depth, payload)?;
                    }
                }
            }
        }
        SurfaceNode::Field { children, .. } if children.is_empty() => {
            return Err(SurfaceError::new("field requires children"));
        }
        SurfaceNode::Form { submit, .. } => {
            if ctx.inside_form {
                return Err(SurfaceError::new("form may not nest inside form"));
            }
            validate_action(submit, depth, payload)?;
        }
        SurfaceNode::Radio {
            name,
            options,
            value,
            ..
        } => {
            if name.is_empty() {
                return Err(SurfaceError::new("radio requires a non-empty name"));
            }
            validate_options(options, "radio", elems)?;
            if let Some(v) = value {
                if !options.iter().any(|o| &o.value == v) {
                    return Err(SurfaceError::new(format!(
                        "radio value \"{v}\" is not one of its options"
                    )));
                }
            }
        }
        SurfaceNode::ListItem {
            title,
            avatar,
            action,
            ..
        } => {
            if !ctx.parent_is_list {
                return Err(SurfaceError::new(
                    "listItem may only appear as a direct child of list",
                ));
            }
            if title.is_empty() {
                return Err(SurfaceError::new("listItem title must be non-empty"));
            }
            if avatar.as_deref() == Some("") {
                return Err(SurfaceError::new("listItem avatar must be non-empty"));
            }
            if let Some(action) = action {
                validate_action(action, depth, payload)?;
            }
        }
        SurfaceNode::Custom { kind, props, .. } => {
            if kind.is_empty() {
                return Err(SurfaceError::new("custom node kind must be non-empty"));
            }
            if kind.contains(char::is_whitespace) {
                return Err(SurfaceError::new(format!(
                    "custom node kind \"{kind}\" must not contain whitespace"
                )));
            }
            if kind.starts_with("aiux.") {
                return Err(SurfaceError::new(format!(
                    "custom node kind \"{kind}\" uses the reserved aiux.* prefix"
                )));
            }
            // `props` is free-form data but not free of the payload budget.
            budget_map(props, depth, payload)?;
        }
        SurfaceNode::Button { label, action, .. } => {
            if label.is_empty() {
                return Err(SurfaceError::new("button label must be non-empty"));
            }
            validate_action(action, depth, payload)?;
        }
        SurfaceNode::Menu { items, .. } => {
            if items.is_empty() {
                return Err(SurfaceError::new("menu items must be non-empty"));
            }
            budget_elems(items.len(), elems)?;
            for MenuItem { label, action, .. } in items {
                if label.is_empty() {
                    return Err(SurfaceError::new("menu item label must be non-empty"));
                }
                validate_action(action, depth, payload)?;
            }
        }
        SurfaceNode::Progress { value, max, .. } => {
            if let (Some(v), Some(m)) = (value, max) {
                if *m <= 0.0 {
                    return Err(SurfaceError::new("progress max must be > 0"));
                }
                if *v < 0.0 || *v > *m {
                    return Err(SurfaceError::new("progress value outside 0..=max"));
                }
            }
        }
        SurfaceNode::Input { name, .. }
        | SurfaceNode::Textarea { name, .. }
        | SurfaceNode::Select { name, .. }
        | SurfaceNode::Checkbox { name, .. }
            if name.is_empty() =>
        {
            return Err(SurfaceError::new(format!(
                "{} requires a non-empty name",
                node.kind()
            )));
        }
        SurfaceNode::Select { options, .. } => validate_options(options, "select", elems)?,
        _ => {}
    }
    if ctx.inside_actions && !matches!(node, SurfaceNode::Button { .. } | SurfaceNode::Menu { .. })
    {
        return Err(SurfaceError::new(
            "\"actions\" may only contain button/menu nodes",
        ));
    }
    let child_ctx = Ctx {
        inside_actions: matches!(node, SurfaceNode::Actions { .. }) || ctx.inside_actions,
        inside_form: matches!(node, SurfaceNode::Form { .. }) || ctx.inside_form,
        parent_is_list: matches!(node, SurfaceNode::List { .. }),
    };
    for child in node.children() {
        validate_node(child, depth + 1, child_ctx, count, payload, elems)?;
    }
    Ok(())
}

fn validate_options(
    options: &[SelectOption],
    kind: &str,
    elems: &mut usize,
) -> Result<(), SurfaceError> {
    if options.is_empty() {
        return Err(SurfaceError::new(format!("{kind} requires options")));
    }
    budget_elems(options.len(), elems)?;
    let mut seen = std::collections::BTreeSet::new();
    for opt in options {
        if !seen.insert(&opt.value) {
            return Err(SurfaceError::new(format!(
                "duplicate {kind} option \"{}\"",
                opt.value
            )));
        }
    }
    Ok(())
}

fn validate_action(action: &Action, depth: usize, payload: &mut usize) -> Result<(), SurfaceError> {
    if action.id.is_empty() {
        return Err(SurfaceError::new("action id must be non-empty"));
    }
    if action.id.contains(char::is_whitespace) {
        return Err(SurfaceError::new(format!(
            "action id \"{}\" must not contain whitespace",
            action.id
        )));
    }
    budget_map(&action.payload, depth, payload)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::node::SurfaceTree;

    fn parse(json: &str) -> SurfaceTree {
        serde_json::from_str(json).unwrap()
    }

    #[test]
    fn valid_surface_passes() {
        let tree = parse(
            r#"{"id":"s1","root":{"type":"surface","children":[
               {"type":"text","text":"hi"}]}}"#,
        );
        validate(&tree).unwrap();
    }

    #[test]
    fn non_surface_root_rejected() {
        let tree = parse(r#"{"id":"s1","root":{"type":"text","text":"hi"}}"#);
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn raw_rejects_unknown_keys() {
        let json = serde_json::json!({
            "type": "card", "position": "absolute", "children": []
        });
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn raw_rejects_unknown_node_type() {
        let json = serde_json::json!({"type": "webview", "src": "https://x"});
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn actions_children_constrained() {
        let tree = parse(
            r#"{"id":"s1","root":{"type":"surface","children":[
               {"type":"actions","children":[{"type":"text","text":"x"}]}]}}"#,
        );
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn image_size_accepted_and_preserved() {
        let root = serde_json::json!({"type": "surface", "children": [
            {"type": "image", "src": "data:image/png;base64,AAAA", "alt": "",
             "size": "md", "radius": "full"},
            {"type": "actions", "alignment": "start", "children": [
                {"type": "button", "label": "Go", "action": {"id": "go"}}
            ]}
        ]});
        validate_raw(&root).unwrap();
        let tree = parse(&serde_json::json!({"id": "s1", "root": root}).to_string());
        validate(&tree).unwrap();
        let wire = serde_json::to_value(&tree.root).unwrap();
        assert_eq!(wire["children"][0]["size"], "md");
        assert_eq!(wire["children"][0]["radius"], "full");
        assert_eq!(wire["children"][1]["alignment"], "start");
    }

    #[test]
    fn plain_list_and_avatar_row_accepted_and_preserved() {
        let root = serde_json::json!({"type": "surface", "children": [
            {"type": "list", "plain": true, "children": [
                {"type": "listItem", "title": "Dev, 29", "subtitle": "Closest",
                 "avatar": "data:image/png;base64,AAAA",
                 "action": {"id": "open"}}
            ]}
        ]});
        validate_raw(&root).unwrap();
        let tree = parse(&serde_json::json!({"id": "s1", "root": root}).to_string());
        validate(&tree).unwrap();
        let wire = serde_json::to_value(&tree.root).unwrap();
        assert_eq!(wire["children"][0]["plain"], true);
        assert_eq!(
            wire["children"][0]["children"][0]["avatar"],
            "data:image/png;base64,AAAA"
        );
    }

    #[test]
    fn empty_avatar_rejected() {
        let tree = parse(
            r#"{"id":"s1","root":{"type":"list","children":[{"type":"listItem","title":"A","avatar":""}]}}"#,
        );
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn image_unknown_size_rejected() {
        let json = r#"{"type":"image","src":"https://x/a.png","size":"huge"}"#;
        assert!(serde_json::from_str::<crate::node::SurfaceNode>(json).is_err());
    }

    #[test]
    fn table_row_width_enforced() {
        let tree = parse(
            r#"{"id":"s1","root":{"type":"surface","children":[
               {"type":"table","headers":["a","b"],"rows":[["1"]]}]}}"#,
        );
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn whitespace_action_id_rejected() {
        let tree = parse(
            r#"{"id":"s1","root":{"type":"surface","children":[
               {"type":"button","label":"Go","action":{"id":"has space"}}]}}"#,
        );
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn raw_rejects_deep_custom_props() {
        // props nesting deeper than MAX_DEPTH inside a single custom node.
        let mut props = serde_json::json!("leaf");
        for _ in 0..=MAX_DEPTH {
            props = serde_json::json!({"k": props});
        }
        let json = serde_json::json!({
            "type": "custom", "kind": "acme.widget", "props": props
        });
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn raw_rejects_oversized_custom_props() {
        let props: serde_json::Map<String, Value> = (0..MAX_PAYLOAD_ELEMS)
            .map(|i| (format!("k{i}"), serde_json::json!(i)))
            .collect();
        let json = serde_json::json!({
            "type": "custom", "kind": "acme.widget", "props": props
        });
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn raw_rejects_oversized_action_payload() {
        let payload: serde_json::Map<String, Value> = (0..MAX_PAYLOAD_ELEMS)
            .map(|i| (format!("k{i}"), serde_json::json!(i)))
            .collect();
        let json = serde_json::json!({
            "type": "button", "label": "Go",
            "action": {"id": "a1", "payload": payload}
        });
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn ordinary_properties_do_not_consume_payload_budget() {
        // 2,049 text children: the node count stays under MAX_NODES and
        // ordinary scalar properties are never charged to the payload
        // budget — both gates must accept.
        let children: Vec<Value> = (0..2049)
            .map(|i| serde_json::json!({"type": "text", "text": format!("line {i}")}))
            .collect();
        let json = serde_json::json!({"type": "surface", "children": children});
        validate_raw(&json).unwrap();
        let tree = parse(&serde_json::json!({"id": "s1", "root": json}).to_string());
        validate(&tree).unwrap();
    }

    #[test]
    fn raw_rejects_oversized_table_rows() {
        let rows: Vec<Value> = (0..MAX_ELEMENTS)
            .map(|i| serde_json::json!([format!("r{i}")]))
            .collect();
        let json = serde_json::json!({
            "type": "table", "headers": ["h"], "rows": rows
        });
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn typed_validate_rejects_oversized_options() {
        let options: Vec<Value> = (0..MAX_ELEMENTS + 1)
            .map(|i| serde_json::json!({"value": format!("v{i}"), "label": format!("o{i}")}))
            .collect();
        let tree = parse(
            &serde_json::json!({
                "id": "s1",
                "root": {"type": "surface", "children": [
                    {"type": "select", "name": "s", "options": options}
                ]}
            })
            .to_string(),
        );
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn raw_rejects_deep_action_payload() {
        let mut payload = serde_json::json!("leaf");
        for _ in 0..=MAX_DEPTH {
            payload = serde_json::json!({"k": payload});
        }
        let json = serde_json::json!({
            "type": "button", "label": "Go",
            "action": {"id": "a1", "payload": payload}
        });
        assert!(validate_raw(&json).is_err());
    }

    #[test]
    fn typed_validate_rejects_deep_custom_props() {
        let mut inner = serde_json::json!("leaf");
        for _ in 0..=MAX_DEPTH {
            inner = serde_json::json!({"k": inner});
        }
        let tree = parse(
            &serde_json::json!({
                "id": "s1",
                "root": {"type": "surface", "children": [
                    {"type": "custom", "kind": "acme.widget", "props": {"k": inner}}
                ]}
            })
            .to_string(),
        );
        assert!(validate(&tree).is_err());
    }

    #[test]
    fn reasonable_custom_props_pass() {
        let tree = parse(
            r#"{"id":"s1","root":{"type":"surface","children":[
               {"type":"custom","kind":"acme.sparkline",
                "props":{"values":[1,2,3],"color":"blue"}}]}}"#,
        );
        validate(&tree).unwrap();
    }
}
