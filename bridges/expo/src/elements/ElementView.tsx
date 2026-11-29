import { requireNativeView, requireOptionalNativeModule } from "expo";
import { useMemo, useState, type ComponentType } from "react";
import {
  View,
  type NativeSyntheticEvent,
  type StyleProp,
  type ViewStyle,
} from "react-native";

import {
  parseContentHeight,
  parseElementEvent,
  type NativeContentSizeEvent,
  type NativeElementEvent,
} from "./events.js";
import type {
  AIElementComponent,
  AIElementProps,
  AIElementSizing,
} from "./types.js";

/** Name of the Expo module and of its one view. */
export const ELEMENT_VIEW_NAME = "AIUXElement";

export interface NativeElementViewProps {
  /** Element id from `design/elements.json`. */
  element: string;
  propsJson: string;
  theme?: string | undefined;
  sizing: AIElementSizing;
  style?: StyleProp<ViewStyle>;
  onElementEvent?: (event: NativeSyntheticEvent<NativeElementEvent>) => void;
  onContentSize?: (event: NativeSyntheticEvent<NativeContentSizeEvent>) => void;
}

let cachedView: ComponentType<NativeElementViewProps> | null | undefined;

/** `null` when the native module is not linked (Expo Go, tests). */
function getElementView(): ComponentType<NativeElementViewProps> | null {
  if (cachedView !== undefined) return cachedView;
  try {
    cachedView = requireOptionalNativeModule(ELEMENT_VIEW_NAME)
      ? requireNativeView<NativeElementViewProps>(ELEMENT_VIEW_NAME)
      : null;
  } catch {
    cachedView = null;
  }
  return cachedView;
}

/** One typed wrapper around the generic native element view. */
export function createNativeElement<T>(
  element: string,
  displayName: string,
  defaultSizing: AIElementSizing = "intrinsic",
): AIElementComponent<T> {
  function Element({
    data,
    onEvent,
    style,
    theme,
    sizing = defaultSizing,
  }: AIElementProps<T>) {
    // The native view sizes its own Yoga node. This height is the fallback for
    // when that update is dropped; both come from the same measurement.
    const [height, setHeight] = useState<number>();
    const propsJson = useMemo(() => JSON.stringify(data), [data]);
    const themeJson = useMemo(
      () =>
        theme === undefined || typeof theme === "string"
          ? theme
          : JSON.stringify(theme),
      [theme],
    );

    const NativeView = getElementView();
    if (!NativeView) return <View style={style} />;

    const sizingStyle =
      sizing === "fill"
        ? { flex: 1 }
        : height === undefined
          ? undefined
          : { height };

    return (
      <NativeView
        // Native keeps the measured height on its Yoga node, so remount when
        // the sizing mode changes.
        key={sizing}
        element={element}
        propsJson={propsJson}
        theme={themeJson}
        sizing={sizing}
        style={[sizingStyle, style]}
        onElementEvent={(event) =>
          onEvent?.(parseElementEvent(event.nativeEvent))
        }
        onContentSize={(event) => {
          if (sizing !== "intrinsic") return;
          const next = parseContentHeight(event.nativeEvent);
          if (next !== undefined) setHeight(next);
        }}
      />
    );
  }
  Element.displayName = displayName;
  return Element;
}
