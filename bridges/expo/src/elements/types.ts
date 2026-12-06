import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import type { FunctionComponent } from "react";
import type { StyleProp, ViewStyle } from "react-native";

import type { AIUXComposerStyle, AIUXThemeInput } from "../types.js";

/**
 * `"intrinsic"`: the element owns its height and follows its content.
 * `"fill"`: the element takes the size that `style` and the parent give it.
 */
export type AIElementSizing = "intrinsic" | "fill";

export interface AIElementProps<T> {
  /**
   * Element data. It crosses to native as JSON and is compared by reference,
   * so pass a new object when something changes.
   */
  data: T;
  /** Every interaction leaves the element as `{ action, payload }`. */
  onEvent?: ((event: ElementEvent) => void) | undefined;
  style?: StyleProp<ViewStyle> | undefined;
  /** Element views apply `colors` and `colorScheme`; other roles are ignored. */
  theme?: AIUXThemeInput | string | undefined;
  /**
   * Defaults to `"intrinsic"`, except `AIChat`, which defaults to `"fill"`.
   * Native chat always fills: it scrolls its own content. Give `AIChat` a
   * `key` per conversation so scroll position and draft do not carry over.
   */
  sizing?: AIElementSizing | undefined;
  /**
   * How a prompt input is drawn (iOS). `"glass"` uses Liquid Glass with round
   * controls where the system has it.
   */
  composerStyle?: AIUXComposerStyle | undefined;
  /** What a prompt input's leading button is for (iOS, default `"files"`). */
  attachKind?: "files" | "options" | undefined;
}

export type AIElementComponent<T> = FunctionComponent<AIElementProps<T>>;
