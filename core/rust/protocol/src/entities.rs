//! AIUX Protocol v1 — core entities (plan §3).
//!
//! Serde models are the single source of truth. Wire format is camelCase;
//! entities carry `extra` catch-alls so unknown optional fields are tolerated
//! and round-trip forward-compatibly (plan §21, ADR 0003).

use std::collections::BTreeMap;

use schemars::JsonSchema;
use serde::de::{DeserializeOwned, Error as _};
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use serde_json::{Map, Value};

pub use aiux_surfaces::{
    Action, ArtifactPreview, ArtifactWorkspace, SurfaceDescriptor, SurfaceNode,
};

/// A semantic surface tree (re-exported from `aiux-surfaces`, the schema owner).
pub type Surface = aiux_surfaces::SurfaceTree;

fn default_true() -> bool {
    true
}

fn parses_as<T: DeserializeOwned>(value: &Value) -> bool {
    T::deserialize(value).is_ok()
}

fn is_unit_fraction(value: &Value) -> bool {
    value.as_f64().is_some_and(|v| (0.0..=1.0).contains(&v))
}

/// Serde for an entity with fields that 0.1 did not define, so 0.1 data may
/// hold anything under those names. A value that fails its field's check stays
/// in `extra` as written. Pair with `#[serde(remote = "Self")]`.
macro_rules! lenient_fields {
    ($entity:ident { $($key:literal: $recognised:expr),+ $(,)? }) => {
        impl Serialize for $entity {
            fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
                // The inherent method derived through `remote`.
                $entity::serialize(self, serializer)
            }
        }

        impl<'de> Deserialize<'de> for $entity {
            fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
                let mut fields = Map::<String, Value>::deserialize(deserializer)?;
                let mut unrecognised = BTreeMap::new();
                $(
                    let recognised: fn(&Value) -> bool = $recognised;
                    if fields.get($key).is_some_and(|v| !recognised(v)) {
                        unrecognised.extend(fields.remove_entry($key));
                    }
                )+
                let mut entity =
                    $entity::deserialize(Value::Object(fields)).map_err(D::Error::custom)?;
                entity.extra.append(&mut unrecognised);
                Ok(entity)
            }
        }
    };
}

/// A declared session capability (e.g. `tools.execute`, `files.upload`).
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Capability {
    /// Capability identifier.
    pub id: String,
    /// Human-readable description.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
    /// Whether the capability is enabled (default true).
    #[serde(default = "default_true")]
    pub enabled: bool,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// A contextual entity injected into the session (file, record, URL, ...).
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ContextEntity {
    /// Stable identifier.
    pub id: String,
    /// Semantic kind, e.g. `file`, `issue`, `customer`.
    pub kind: String,
    /// Display label.
    pub label: String,
    /// Longer description.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
    /// Link target for the renderer.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub uri: Option<String>,
    /// Free-form structured data for the host/renderer.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub data: Option<Value>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// An AI interaction session.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Session {
    /// Session identifier — matches the event envelope `sessionId`.
    pub id: String,
    /// Display title.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<String>,
    /// Creation timestamp (ISO-8601, supplied by the host).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub created_at: Option<String>,
    /// Declared capabilities.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub capabilities: Vec<Capability>,
    /// Context entities bound to the session.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub context: Vec<ContextEntity>,
    /// Free-form host metadata.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub metadata: Option<Value>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Message author role.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum MessageRole {
    User,
    Assistant,
    System,
    Tool,
}

/// Message lifecycle status.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum MessageStatus {
    Streaming,
    Complete,
    Failed,
    Cancelled,
}

/// A session message composed of typed parts.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Message {
    /// Stable identifier.
    pub id: String,
    /// Author role.
    pub role: MessageRole,
    /// Lifecycle status.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub status: Option<MessageStatus>,
    /// Ordered parts.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub parts: Vec<Part>,
    /// Creation timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub created_at: Option<String>,
    /// Free-form host metadata.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub metadata: Option<Value>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Structured error payload (entity name `error` on the wire).
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct AiuxError {
    /// Stable machine-readable code.
    pub code: String,
    /// Human-readable message.
    pub message: String,
    /// Whether the operation may be retried.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub retryable: Option<bool>,
    /// Additional detail for debugging.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub detail: Option<Value>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Upload/processing state of an attachment.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum AttachmentState {
    Idle,
    Uploading,
    Processing,
    Error,
    Done,
}

/// A file/media reference carried by parts or messages.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(remote = "Self", rename_all = "camelCase")]
pub struct Attachment {
    /// Stable identifier.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// File name.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// MIME type.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub mime_type: Option<String>,
    /// Resource URI (host-mediated).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub uri: Option<String>,
    /// Size in bytes.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub size_bytes: Option<u64>,
    /// Upload/processing state.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub state: Option<AttachmentState>,
    /// Upload progress, `0.0..=1.0` (enforced by the reducer on parts).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub progress: Option<f64>,
    /// Why the upload or processing failed.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error_text: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

lenient_fields!(Attachment {
    "state": parses_as::<AttachmentState>,
    "progress": is_unit_fraction,
    "errorText": parses_as::<String>,
});

/// A source citation.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Citation {
    /// Stable identifier.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Source title.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<String>,
    /// Source URI.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub uri: Option<String>,
    /// Quoted snippet.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub snippet: Option<String>,
    /// Origin identifier (index, tool, document store, ...).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub source: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Normalized progress value.
#[derive(Debug, Clone, Default, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Progress {
    /// Units complete.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub current: Option<f64>,
    /// Total units.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub total: Option<f64>,
    /// Progress label.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub label: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Token and cost accounting for a run.
#[derive(Debug, Clone, Default, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Usage {
    /// Prompt tokens.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub input_tokens: Option<u64>,
    /// Completion tokens.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub output_tokens: Option<u64>,
    /// Reasoning tokens.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub reasoning_tokens: Option<u64>,
    /// Prompt tokens served from cache.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cached_tokens: Option<u64>,
    /// Total tokens.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub total_tokens: Option<u64>,
    /// Context window size.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub max_tokens: Option<u64>,
    /// Cost in US dollars.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cost_usd: Option<f64>,
    /// Model that produced the usage.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub model_id: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Tool lifecycle status.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum ToolStatus {
    Running,
    Completed,
    Failed,
}

/// A tool invocation tracked by the session.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Tool {
    /// Stable identifier.
    pub id: String,
    /// Tool name.
    pub name: String,
    /// Lifecycle status.
    pub status: ToolStatus,
    /// Invocation input.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub input: Option<Value>,
    /// Latest progress.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub progress: Option<Progress>,
    /// Result on success.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub result: Option<Value>,
    /// Error on failure.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<AiuxError>,
    /// Start timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub started_at: Option<String>,
    /// Completion timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub completed_at: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Approval lifecycle status (plan §23). `approved` → `executed` is the only
/// permitted terminal-to-terminal transition; resolutions on an already
/// resolved approval are absorbed as no-ops so replays never re-execute.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum ApprovalStatus {
    Requested,
    Approved,
    Rejected,
    Expired,
    Executed,
}

/// The decision carried by `approval.resolved`.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum ApprovalDecision {
    Approved,
    Rejected,
    Expired,
    Executed,
}

/// Recorded resolution of an approval.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ApprovalResolution {
    /// Resolution outcome.
    pub decision: ApprovalDecision,
    /// Who/what resolved it (`user`, `host`, `timeout`, ...).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub resolved_by: Option<String>,
    /// Optional note attached to the resolution.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub note: Option<String>,
    /// Resolution timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub resolved_at: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// An approval request tracked by the session.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Approval {
    /// Stable identifier.
    pub id: String,
    /// What is being approved.
    pub prompt: String,
    /// Longer description.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
    /// Tool invocation this approval gates, if any.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tool_id: Option<String>,
    /// Semantic action executed on approval (data only — §23).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub action: Option<Action>,
    /// Lifecycle status.
    pub status: ApprovalStatus,
    /// Expiry timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub expires_at: Option<String>,
    /// Recorded resolution, once resolved.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub resolution: Option<ApprovalResolution>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// A versioned artifact produced during the session.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Artifact {
    /// Stable identifier.
    pub id: String,
    /// Semantic kind, e.g. `code`, `document`, `dashboard`.
    pub kind: String,
    /// Display title.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<String>,
    /// Monotonic revision; bumps on every `artifact.updated`.
    #[serde(default)]
    pub revision: u64,
    /// Inline content (text/code/JSON).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub content: Option<String>,
    /// External content URI (host-mediated).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub uri: Option<String>,
    /// Free-form host metadata.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub metadata: Option<Value>,
    /// Inline preview contract — what an artifact card shows (ADR 0007).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub preview: Option<ArtifactPreview>,
    /// Opened-workspace contract — how the artifact presents when opened
    /// (ADR 0007).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub workspace: Option<ArtifactWorkspace>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Run lifecycle status.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum RunStatus {
    Running,
    Completed,
    Failed,
    Cancelled,
}

/// A run: one agent execution span within a session.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(remote = "Self", rename_all = "camelCase")]
pub struct Run {
    /// Stable identifier.
    pub id: String,
    /// Lifecycle status.
    pub status: RunStatus,
    /// Previous run this run retries, if any.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub retry_of: Option<String>,
    /// Message the run responds to, if any.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub input_message_id: Option<String>,
    /// Result on success.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub result: Option<Value>,
    /// Error on failure.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<AiuxError>,
    /// Token and cost accounting.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub usage: Option<Usage>,
    /// Start timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub started_at: Option<String>,
    /// End timestamp (ISO-8601, host-supplied).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub completed_at: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

lenient_fields!(Run {
    "usage": parses_as::<Usage>,
});

/// Severity for `status` parts.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum StatusLevel {
    Info,
    Success,
    Warning,
    Error,
}

/// `text` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct TextPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Text content; `text.delta` events append here.
    pub text: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `markdown` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct MarkdownPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Markdown source; `text.delta` events append here.
    pub markdown: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `code` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct CodePart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Code source.
    pub code: String,
    /// Language hint.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub language: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `image` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ImagePart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Image attachment.
    pub attachment: Attachment,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `attachment` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct AttachmentPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Attachment reference.
    pub attachment: Attachment,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `citation` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct CitationPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Citation.
    pub citation: Citation,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `tool` part — references a session-level `Tool` record.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ToolPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Referenced tool id.
    pub tool_id: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `approval` part — references a session-level `Approval` record.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ApprovalPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Referenced approval id.
    pub approval_id: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `artifact` part — references a session-level `Artifact`.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ArtifactPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Referenced artifact id.
    pub artifact_id: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `status` part — an inline status line.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct StatusPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Status text.
    pub text: String,
    /// Severity level.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub level: Option<StatusLevel>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `progress` part — an inline progress indicator.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ProgressPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Progress value.
    pub progress: Progress,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `surface` part — references a session-level `Surface`.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct SurfacePart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Referenced surface id.
    pub surface_id: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `error` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ErrorPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// The error.
    pub error: AiuxError,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Progress of a step, plan, task or subagent.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum StepStatus {
    Pending,
    Running,
    Complete,
    Error,
}

/// Streaming state of a `reasoning` part.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum ReasoningState {
    Streaming,
    Done,
}

/// `reasoning` part — model reasoning text.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct ReasoningPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Reasoning text; `text.delta` events append here.
    pub text: String,
    /// Streaming state.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub state: Option<ReasoningState>,
    /// Time spent reasoning, in milliseconds.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub duration_ms: Option<u64>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Presentation of a `steps` part.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum StepsVariant {
    ChainOfThought,
    Plan,
    Task,
    Queue,
    Subagent,
}

/// One entry of a `steps` part; may nest further steps.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct StepItem {
    /// Stable identifier.
    pub id: String,
    /// Step title.
    pub title: String,
    /// Step status.
    pub status: StepStatus,
    /// Longer description.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub detail: Option<String>,
    /// Icon hint (`none`, `search`, `file`).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub icon: Option<String>,
    /// Files the step touched.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub files: Vec<String>,
    /// Result labels, e.g. host names.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub results: Vec<String>,
    /// Nested steps.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub items: Vec<StepItem>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `steps` part — chain of thought, plan, task, queue or subagent.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct StepsPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Presentation variant.
    pub variant: StepsVariant,
    /// Title (a subagent's name).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<String>,
    /// Longer description.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
    /// Overall status.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub status: Option<StepStatus>,
    /// Ordered steps.
    pub items: Vec<StepItem>,
    /// Model running a subagent.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub model: Option<String>,
    /// Elapsed time in milliseconds.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub duration_ms: Option<u64>,
    /// Subagent task description.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub task: Option<String>,
    /// Tools available to a subagent.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub tools: Vec<String>,
    /// Subagent output text.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub output: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `checkpoint` part — a labelled restore point.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct CheckpointPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Checkpoint label.
    pub label: String,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// One suggested follow-up.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct SuggestionItem {
    /// Stable identifier.
    pub id: String,
    /// Display label.
    pub label: String,
    /// Prompt to send; the renderer falls back to `label`.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub prompt: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `suggestions` part — suggested follow-ups.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct SuggestionsPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Ordered suggestions.
    pub items: Vec<SuggestionItem>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Kind of a file tree entry.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum FileTreeEntryKind {
    File,
    Folder,
}

/// One path in a `fileTree` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct FileTreeEntry {
    /// Slash-separated path.
    pub path: String,
    /// File or folder.
    pub kind: FileTreeEntryKind,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `fileTree` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct FileTreePart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Entries in display order.
    pub entries: Vec<FileTreeEntry>,
    /// Selected path.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub selected_path: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// One frame of a `stackTrace` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct StackFrame {
    /// Function name.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub function_name: Option<String>,
    /// Source file.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub file: Option<String>,
    /// Line number.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub line: Option<u32>,
    /// Column number.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub column: Option<u32>,
    /// Framework or dependency frame.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub internal: Option<bool>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `stackTrace` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct StackTracePart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Error class name.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error_type: Option<String>,
    /// Error message.
    pub message: String,
    /// Frames, innermost first as the producer reports them.
    pub frames: Vec<StackFrame>,
    /// Unparsed trace text.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub raw: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Lifecycle status of a `terminal` part.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum TerminalStatus {
    Running,
    Done,
    Error,
}

/// `terminal` part — command output.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct TerminalPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Command line.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub command: Option<String>,
    /// Output, possibly with ANSI SGR codes; `text.delta` events append here.
    pub output: String,
    /// Command status.
    pub status: TerminalStatus,
    /// Process exit code.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub exit_code: Option<i32>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// Outcome of one test case.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, JsonSchema, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum TestStatus {
    Passed,
    Failed,
    Skipped,
    Running,
}

/// One test case.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct TestCase {
    /// Test name.
    pub name: String,
    /// Outcome.
    pub status: TestStatus,
    /// Run time in milliseconds.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub duration_ms: Option<u64>,
    /// Failure message.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error_message: Option<String>,
    /// Failure stack.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error_stack: Option<String>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// A named group of test cases.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct TestSuite {
    /// Suite name.
    pub name: String,
    /// Test cases.
    pub tests: Vec<TestCase>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// `testResults` part.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct TestResultsPart {
    /// Stable part identifier within its message.
    pub id: String,
    /// Suites in run order.
    pub suites: Vec<TestSuite>,
    /// Total run time in milliseconds.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub duration_ms: Option<u64>,
    /// Unknown optional fields preserved for forward compatibility.
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

/// A typed part within a message (all 21 protocol part kinds; plan §3,
/// ADR 0008). Serialized internally tagged: `{"type": "text", "text": "..."}`.
#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema, PartialEq)]
#[serde(tag = "type", rename_all = "camelCase")]
pub enum Part {
    /// Plain text (supports `text.delta` append).
    #[serde(rename = "text")]
    Text(TextPart),
    /// Markdown (supports `text.delta` append).
    #[serde(rename = "markdown")]
    Markdown(MarkdownPart),
    /// Code block.
    #[serde(rename = "code")]
    Code(CodePart),
    /// Image attachment.
    #[serde(rename = "image")]
    Image(ImagePart),
    /// Generic attachment.
    #[serde(rename = "attachment")]
    Attachment(AttachmentPart),
    /// Source citation.
    #[serde(rename = "citation")]
    Citation(CitationPart),
    /// Reference to a session-level tool record.
    #[serde(rename = "tool")]
    Tool(ToolPart),
    /// Reference to a session-level approval record.
    #[serde(rename = "approval")]
    Approval(ApprovalPart),
    /// Reference to a session-level artifact.
    #[serde(rename = "artifact")]
    Artifact(ArtifactPart),
    /// Inline status line.
    #[serde(rename = "status")]
    Status(StatusPart),
    /// Inline progress indicator.
    #[serde(rename = "progress")]
    Progress(ProgressPart),
    /// Reference to a session-level surface.
    #[serde(rename = "surface")]
    Surface(SurfacePart),
    /// Error content.
    #[serde(rename = "error")]
    Error(ErrorPart),
    /// Model reasoning (supports `text.delta` append).
    #[serde(rename = "reasoning")]
    Reasoning(ReasoningPart),
    /// Chain of thought, plan, task, queue or subagent.
    #[serde(rename = "steps")]
    Steps(StepsPart),
    /// Labelled restore point.
    #[serde(rename = "checkpoint")]
    Checkpoint(CheckpointPart),
    /// Suggested follow-ups.
    #[serde(rename = "suggestions")]
    Suggestions(SuggestionsPart),
    /// File tree.
    #[serde(rename = "fileTree")]
    FileTree(FileTreePart),
    /// Stack trace.
    #[serde(rename = "stackTrace")]
    StackTrace(StackTracePart),
    /// Command output (supports `text.delta` append).
    #[serde(rename = "terminal")]
    Terminal(TerminalPart),
    /// Test run results.
    #[serde(rename = "testResults")]
    TestResults(TestResultsPart),
}

impl Part {
    /// The part's stable identifier.
    pub fn id(&self) -> &str {
        match self {
            Self::Text(p) => &p.id,
            Self::Markdown(p) => &p.id,
            Self::Code(p) => &p.id,
            Self::Image(p) => &p.id,
            Self::Attachment(p) => &p.id,
            Self::Citation(p) => &p.id,
            Self::Tool(p) => &p.id,
            Self::Approval(p) => &p.id,
            Self::Artifact(p) => &p.id,
            Self::Status(p) => &p.id,
            Self::Progress(p) => &p.id,
            Self::Surface(p) => &p.id,
            Self::Error(p) => &p.id,
            Self::Reasoning(p) => &p.id,
            Self::Steps(p) => &p.id,
            Self::Checkpoint(p) => &p.id,
            Self::Suggestions(p) => &p.id,
            Self::FileTree(p) => &p.id,
            Self::StackTrace(p) => &p.id,
            Self::Terminal(p) => &p.id,
            Self::TestResults(p) => &p.id,
        }
    }

    /// Discriminant name as it appears on the wire.
    pub fn kind(&self) -> &'static str {
        match self {
            Self::Text(_) => "text",
            Self::Markdown(_) => "markdown",
            Self::Code(_) => "code",
            Self::Image(_) => "image",
            Self::Attachment(_) => "attachment",
            Self::Citation(_) => "citation",
            Self::Tool(_) => "tool",
            Self::Approval(_) => "approval",
            Self::Artifact(_) => "artifact",
            Self::Status(_) => "status",
            Self::Progress(_) => "progress",
            Self::Surface(_) => "surface",
            Self::Error(_) => "error",
            Self::Reasoning(_) => "reasoning",
            Self::Steps(_) => "steps",
            Self::Checkpoint(_) => "checkpoint",
            Self::Suggestions(_) => "suggestions",
            Self::FileTree(_) => "fileTree",
            Self::StackTrace(_) => "stackTrace",
            Self::Terminal(_) => "terminal",
            Self::TestResults(_) => "testResults",
        }
    }
}
