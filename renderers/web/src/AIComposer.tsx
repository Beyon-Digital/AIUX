import type {
  ChatStatus,
  ElementEvent,
} from "@beyond-digital/aiux-protocol-types/elements";
import { useState, type JSX } from "react";
import {
  PromptInput,
  PromptInputAttachButton,
  PromptInputFooter,
  PromptInputSubmit,
  PromptInputTextarea,
} from "./elements/prompt-input.jsx";
import { useFilePicker } from "./hooks.js";
import { AIUX_ACTIONS, type AiuxAction } from "./types.js";

export interface AIComposerProps {
  /** Emits the `aiux.composer.*` actions (§23 — host decides). */
  onAction?: ((action: AiuxAction) => void) | undefined;
  /** Show the attach affordance (capability-gated by the parent). */
  attachmentsEnabled?: boolean | undefined;
  /** Disable input. */
  disabled?: boolean | undefined;
  placeholder?: string | undefined;
  /**
   * Text the composer starts with. Read once: later values are ignored, so a
   * host may store drafts from `aiux.composer.change` and pass them back.
   */
  defaultDraft?: string | undefined;
  /** `streaming` turns Send into Stop, which emits `aiux.composer.cancel`. */
  status?: ChatStatus | undefined;
}

/**
 * Composer — the one place the renderer produces new user input. Sending emits
 * `aiux.composer.send`; the host dispatches the resulting protocol events.
 * Enter sends, Shift+Enter inserts a newline, Escape clears.
 */
export function AIComposer({
  onAction,
  attachmentsEnabled = true,
  disabled = false,
  placeholder,
  defaultDraft,
  status,
}: AIComposerProps): JSX.Element {
  const [initialDraft] = useState(() => defaultDraft);
  const picker = useFilePicker((files) =>
    onAction?.({ id: AIUX_ACTIONS.composerAttach, payload: { files } }),
  );

  const onEvent = ({ action, payload }: ElementEvent) => {
    // The renderer owns the file picker: the host hears once files are chosen.
    if (action === AIUX_ACTIONS.composerAttach) picker.open();
    else onAction?.({ id: action, payload });
  };

  return (
    <div className="aiux-composer">
      <PromptInput
        value={initialDraft}
        status={status}
        disabled={disabled}
        onEvent={onEvent}
      >
        <PromptInputTextarea
          {...(placeholder === undefined ? {} : { placeholder })}
          onKeyDown={(e) => {
            // With nowhere to send it, the draft stays.
            if (!onAction && e.key === "Enter" && !e.shiftKey) {
              e.preventDefault();
            }
          }}
        />
        <PromptInputFooter>
          {attachmentsEnabled ? (
            <PromptInputAttachButton disabled={disabled || !onAction} />
          ) : null}
          <PromptInputSubmit disabled={!onAction} />
        </PromptInputFooter>
      </PromptInput>
      {attachmentsEnabled ? (
        <input {...picker.inputProps} aria-hidden tabIndex={-1} />
      ) : null}
    </div>
  );
}
