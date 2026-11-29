// GENERATED FILE — DO NOT EDIT.
// Source: protocol/schemas/v1 (+ protocol/versions/v1.json).
// Regenerate with: pnpm --filter @beyond-digital/aiux-protocol-types generate
/* eslint-disable */

/**
 * Upload/processing state of an attachment.
 */
export type AttachmentState = "idle" | "uploading" | "processing" | "error" | "done";

/**
 * A file/media reference carried by parts or messages.
 */
export interface Attachment {
  /**
   * Why the upload or processing failed.
   */
  errorText?: string | null;
  /**
   * Stable identifier.
   */
  id?: string | null;
  /**
   * MIME type.
   */
  mimeType?: string | null;
  /**
   * File name.
   */
  name?: string | null;
  /**
   * Upload progress, `0.0..=1.0` (enforced by the reducer on parts).
   */
  progress?: number | null;
  /**
   * Size in bytes.
   */
  sizeBytes?: number | null;
  /**
   * Upload/processing state.
   */
  state?: AttachmentState | null;
  /**
   * Resource URI (host-mediated).
   */
  uri?: string | null;
  [k: string]: unknown | undefined;
}
