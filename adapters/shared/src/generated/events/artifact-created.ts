// GENERATED FILE — DO NOT EDIT.
// Source: protocol/schemas/v1 (+ protocol/versions/v1.json).
// Regenerate with: pnpm --filter @beyond-digital/aiux-protocol-types generate
/* eslint-disable */

/**
 * AIUX Surface Schema v1 node. Serialized as `{"type": "<kind>", ...}`.
 *
 * The primitive set is closed: `surface`, `card`, `stack`, `row`, `grid`, `heading`, `text`, `markdown`, `code`, `icon`, `image`, `badge`, `divider`, `spacer`, `keyValue`, `list`, `listItem`, `table`, `button`, `menu`, `progress`, `status`, `input`, `textarea`, `select`, `checkbox`, `radio`, `field`, `form`, `actions`, `custom`.
 */
export type SurfaceNode =
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "surface";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Optional card title.
       */
      title?: string | null;
      type: "card";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Stack direction (default vertical).
       */
      direction?: StackDirection | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "stack";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "row";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes laid out into the grid.
       */
      children?: SurfaceNode[];
      /**
       * Column count (≥ 1).
       */
      columns: number;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "grid";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Heading level 1–6 (default 1).
       */
      level?: number | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Heading text.
       */
      text: string;
      type: "heading";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Text content.
       */
      text: string;
      type: "text";
      /**
       * Semantic variant.
       */
      variant?: TextVariant | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Markdown source.
       */
      markdown: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "markdown";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Code source.
       */
      code: string;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Language hint for highlighting.
       */
      language?: string | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "code";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Semantic icon name (renderer-resolved).
       */
      name: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Semantic size.
       */
      size?: IconSize | null;
      type: "icon";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Accessibility label.
       */
      alt?: string | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Draws the image as a fixed square, cropped to fill: `sm` 32, `md` 44, `lg` 64 points. Without it the image keeps its own shape.
       */
      size?: IconSize | null;
      /**
       * Image URI (host-mediated resolution).
       */
      src: string;
      type: "image";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Optional leading icon.
       */
      icon?: string | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Badge text.
       */
      text: string;
      /**
       * Semantic tone.
       */
      tone?: Tone | null;
      type: "badge";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "divider";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Semantic size (default md).
       */
      size?: Gap | null;
      type: "spacer";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Rows.
       */
      items: KeyValueItem[];
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "keyValue";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * List items.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Ordered (numbered) list when true.
       */
      ordered?: boolean;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Draws the rows without a bullet or number when true.
       */
      plain?: boolean;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "list";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Optional caption.
       */
      caption?: string | null;
      /**
       * Column descriptors (richer alternative to `headers`).
       */
      columns?: TableColumn[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Column headers (shorthand; `headers` or `columns` required).
       */
      headers?: string[];
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Rows; each row must match the effective column count. Cells may be bare strings (text cells) or typed cell objects.
       */
      rows: TableCell[][];
      type: "table";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Action emitted on activation.
       */
      action: Action;
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Whether the button is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Button label.
       */
      label: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "button";
      /**
       * Hierarchy variant.
       */
      variant?: ButtonVariant | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Menu entries.
       */
      items: MenuItem[];
      /**
       * Menu trigger label.
       */
      label?: string | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "menu";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Optional label.
       */
      label?: string | null;
      /**
       * Maximum value (default 1.0 semantics are renderer-defined).
       */
      max?: number | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "progress";
      /**
       * Current value (omit for indeterminate).
       */
      value?: number | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Status text.
       */
      text: string;
      /**
       * Semantic tone.
       */
      tone?: Tone | null;
      type: "status";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Whether input is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Author-provided validation message rendered by the renderer.
       */
      errorText?: string | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Semantic input type.
       */
      inputType?: InputType | null;
      /**
       * Field label.
       */
      label?: string | null;
      /**
       * Field name submitted in action payloads.
       */
      name: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Placeholder text.
       */
      placeholder?: string | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Whether input is required.
       */
      required?: boolean;
      type: "input";
      /**
       * Current value.
       */
      value?: string | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Whether input is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Author-provided validation message rendered by the renderer.
       */
      errorText?: string | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Field label.
       */
      label?: string | null;
      /**
       * Field name submitted in action payloads.
       */
      name: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Placeholder text.
       */
      placeholder?: string | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Whether input is required.
       */
      required?: boolean;
      /**
       * Visible row hint.
       */
      rows?: number | null;
      type: "textarea";
      /**
       * Current value.
       */
      value?: string | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Whether input is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Author-provided validation message rendered by the renderer.
       */
      errorText?: string | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Field label.
       */
      label?: string | null;
      /**
       * Field name submitted in action payloads.
       */
      name: string;
      /**
       * Options (must be non-empty).
       */
      options: SelectOption[];
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Placeholder when no value is selected.
       */
      placeholder?: string | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Whether input is required.
       */
      required?: boolean;
      type: "select";
      /**
       * Selected value.
       */
      value?: string | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Checked state.
       */
      checked?: boolean;
      /**
       * Whether input is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Author-provided validation message rendered by the renderer.
       */
      errorText?: string | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Checkbox label.
       */
      label: string;
      /**
       * Field name submitted in action payloads.
       */
      name: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Whether input is required (must be checked before submission).
       */
      required?: boolean;
      type: "checkbox";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Whether input is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Author-provided validation message rendered by the renderer.
       */
      errorText?: string | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Field label.
       */
      label?: string | null;
      /**
       * Field name submitted in action payloads.
       */
      name: string;
      /**
       * Options (must be non-empty; `value` must be one of them).
       */
      options: SelectOption[];
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Whether input is required.
       */
      required?: boolean;
      type: "radio";
      /**
       * Selected value.
       */
      value?: string | null;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes (typically one or more field controls).
       */
      children?: SurfaceNode[];
      /**
       * Whether the field is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Author-provided validation message rendered by the renderer.
       */
      errorText?: string | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Helper text rendered under the controls.
       */
      helperText?: string | null;
      /**
       * Field label.
       */
      label?: string | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Whether the field is required (display semantics).
       */
      required?: boolean;
      type: "field";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Whether the form is disabled.
       */
      disabled?: boolean;
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Action emitted on submit; `fields` is merged into its payload.
       */
      submit: Action;
      /**
       * Submit button label (renderer-chosen default when omitted).
       */
      submitLabel?: string | null;
      type: "form";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Action emitted when the row is activated.
       */
      action?: Action | null;
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Optional leading picture, drawn as a circle in place of `icon`. Same URI rules as `image`; an inline `data:image/…` URI needs no fetch, so a host can send a picture that sits behind a sign-in.
       */
      avatar?: string | null;
      /**
       * Nested content rendered under the row.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Optional leading icon.
       */
      icon?: string | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      /**
       * Optional secondary text.
       */
      subtitle?: string | null;
      /**
       * Row title.
       */
      title: string;
      type: "listItem";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Host-namespaced node kind (`aiux.*` reserved for built-ins).
       */
      kind: string;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Free-form props passed to the registered renderer.
       */
      props?: {
        [k: string]: unknown | undefined;
      };
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "custom";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Cross-axis alignment.
       */
      alignment?: Alignment | null;
      /**
       * Child nodes.
       */
      children?: SurfaceNode[];
      /**
       * Main-axis distribution.
       */
      distribution?: Distribution | null;
      /**
       * Gap between children.
       */
      gap?: Gap | null;
      /**
       * Inner padding.
       */
      padding?: Padding | null;
      /**
       * Corner radius.
       */
      radius?: Radius | null;
      type: "actions";
      [k: string]: unknown | undefined;
    };
/**
 * Cross-axis alignment within a container. An `actions` node that sets one is drawn as a compact inline row aligned that way.
 */
export type Alignment = "start" | "center" | "end" | "stretch";
/**
 * Main-axis distribution of children within a container.
 */
export type Distribution = "start" | "center" | "end" | "spaceBetween" | "spaceAround" | "spaceEvenly";
/**
 * Semantic gap between children (`xs|sm|md|lg|xl`).
 */
export type Gap = "xs" | "sm" | "md" | "lg" | "xl";
/**
 * Semantic padding (`none|xs|sm|md|lg`).
 */
export type Padding = "none" | "xs" | "sm" | "md" | "lg";
/**
 * Semantic corner radius (`sm|md|lg|full`).
 */
export type Radius = "sm" | "md" | "lg" | "full";
/**
 * Stack direction.
 */
export type StackDirection = "vertical" | "horizontal";
/**
 * Semantic text variant.
 */
export type TextVariant = "body" | "caption" | "label" | "emphasis" | "strong" | "muted";
/**
 * Semantic size of an icon (resolved by renderer theme) or of a fixed square image.
 */
export type IconSize = "sm" | "md" | "lg";
/**
 * Semantic tone for badges, statuses, and emphasis.
 */
export type Tone = "default" | "accent" | "muted" | "success" | "warning" | "destructive";
/**
 * Semantic cell alignment within a `table` column.
 */
export type ColumnAlign = "start" | "center" | "end";
/**
 * A `table` cell: a bare string renders as text; an object is a typed cell.
 */
export type TableCell = TypedTableCell | string;
/**
 * A typed `table` cell.
 */
export type TypedTableCell =
  | {
      /**
       * Cell text.
       */
      text: string;
      type: "text";
      [k: string]: unknown | undefined;
    }
  | {
      type: "number";
      /**
       * Cell value.
       */
      value: number;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Badge text.
       */
      text: string;
      /**
       * Semantic tone.
       */
      tone?: Tone | null;
      type: "badge";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Action emitted on activation.
       */
      action: Action;
      /**
       * Affordance label.
       */
      label: string;
      type: "action";
      [k: string]: unknown | undefined;
    };
/**
 * Button hierarchy variant.
 */
export type ButtonVariant = "primary" | "secondary" | "ghost" | "destructive";
/**
 * Input field type (semantic; renderers map to platform keyboards).
 */
export type InputType = "text" | "email" | "number" | "password" | "url";
/**
 * How an opened artifact workspace presents (ADR 0007).
 */
export type WorkspaceMode = "fullscreen" | "detail" | "sheet";

/**
 * The canonical event envelope. `P` defaults to a raw JSON payload for dispatch-time parsing; typed instantiations (`AiuxEvent<SessionCreated>`) are used for schema generation and typed producers.
 */
export interface ArtifactCreatedEvent {
  /**
   * Unique event identifier — replays of a known id are ignored.
   */
  eventId: string;
  /**
   * Type-specific payload.
   */
  payload: ArtifactCreated;
  /**
   * Protocol version of this event.
   */
  protocolVersion?: string;
  /**
   * Monotonic sequence within the session (0-based).
   */
  sequence: number;
  /**
   * Owning session.
   */
  sessionId: string;
  /**
   * Event timestamp (ISO-8601, host-supplied — never core-generated).
   */
  timestamp: string;
  /**
   * Event type, e.g. `session.created`. Unknown values deserialize fine and fail later with `ProtocolError::Unsupported`.
   */
  type: string;
  [k: string]: unknown | undefined;
}
/**
 * `artifact.created`.
 */
export interface ArtifactCreated {
  /**
   * The artifact.
   */
  artifact: Artifact;
  /**
   * Protocol version carried by the payload.
   */
  protocolVersion?: string;
  [k: string]: unknown | undefined;
}
/**
 * A versioned artifact produced during the session.
 */
export interface Artifact {
  /**
   * Inline content (text/code/JSON).
   */
  content?: string | null;
  /**
   * Stable identifier.
   */
  id: string;
  /**
   * Semantic kind, e.g. `code`, `document`, `dashboard`.
   */
  kind: string;
  /**
   * Free-form host metadata.
   */
  metadata?: unknown;
  /**
   * Inline preview contract — what an artifact card shows (ADR 0007).
   */
  preview?: ArtifactPreview | null;
  /**
   * Monotonic revision; bumps on every `artifact.updated`.
   */
  revision?: number;
  /**
   * Display title.
   */
  title?: string | null;
  /**
   * External content URI (host-mediated).
   */
  uri?: string | null;
  /**
   * Opened-workspace contract — how the artifact presents when opened (ADR 0007).
   */
  workspace?: ArtifactWorkspace | null;
  [k: string]: unknown | undefined;
}
/**
 * `artifact.preview` — what an artifact card shows inline: a short summary and/or an inline surface descriptor (ADR 0007).
 */
export interface ArtifactPreview {
  /**
   * Short text summary.
   */
  summary?: string | null;
  /**
   * Inline surface descriptor rendered inside the preview.
   */
  surface?: SurfaceDescriptor | null;
  [k: string]: unknown | undefined;
}
/**
 * An inline surface descriptor: a self-contained semantic node tree carried inside another entity (e.g. `artifact.preview`/`artifact.workspace`) rather than registered as a session surface (ADR 0007).
 */
export interface SurfaceDescriptor {
  /**
   * Stable descriptor identifier (lazy-mount key).
   */
  id: string;
  /**
   * Root node — must be a `surface` node.
   */
  root: SurfaceNode;
  [k: string]: unknown | undefined;
}
/**
 * A key/value row for `keyValue` nodes.
 */
export interface KeyValueItem {
  /**
   * Item label.
   */
  key: string;
  /**
   * Semantic tone for the value (e.g. status-ish rows).
   */
  tone?: Tone | null;
  /**
   * Item value (rendered as text).
   */
  value: string;
  [k: string]: unknown | undefined;
}
/**
 * A `table` column descriptor.
 */
export interface TableColumn {
  /**
   * Semantic cell alignment for the column.
   */
  align?: ColumnAlign | null;
  /**
   * Stable column key (used for alignment/cell mapping).
   */
  key: string;
  /**
   * Column header title.
   */
  title: string;
  [k: string]: unknown | undefined;
}
/**
 * A semantic action emitted by interactive nodes (button, menu).
 *
 * Payloads are data only (§23); the host resolves `id` through its own policy before executing anything.
 */
export interface Action {
  /**
   * Semantic action identifier, e.g. `invoice.approve`.
   */
  id: string;
  /**
   * Arbitrary JSON payload carried to the host.
   */
  payload?: {
    [k: string]: unknown | undefined;
  };
  [k: string]: unknown | undefined;
}
/**
 * A `menu` entry.
 */
export interface MenuItem {
  /**
   * Action emitted when the item is chosen.
   */
  action: Action;
  /**
   * Whether the item is disabled.
   */
  disabled?: boolean;
  /**
   * Optional leading icon.
   */
  icon?: string | null;
  /**
   * Item label.
   */
  label: string;
  [k: string]: unknown | undefined;
}
/**
 * A selectable option for `select` nodes.
 */
export interface SelectOption {
  /**
   * Option display label.
   */
  label: string;
  /**
   * Option value submitted via action payloads.
   */
  value: string;
  [k: string]: unknown | undefined;
}
/**
 * `artifact.workspace` — the contract a host honors when the user opens an artifact: a presentation mode, an optional detail surface descriptor, and a lazy render hint (ADR 0007).
 */
export interface ArtifactWorkspace {
  /**
   * Lazy render hint: the renderer may defer mounting the workspace until it becomes visible.
   */
  lazy?: boolean;
  /**
   * Presentation mode (default `fullscreen`).
   */
  mode?: WorkspaceMode | null;
  /**
   * Detail surface descriptor rendered inside the workspace.
   */
  surface?: SurfaceDescriptor | null;
  [k: string]: unknown | undefined;
}
