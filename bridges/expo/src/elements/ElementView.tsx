import { requireNativeView, requireOptionalNativeModule } from "expo";
import {
  useLayoutEffect,
  useMemo,
  useRef,
  useState,
  type ComponentType,
} from "react";
import {
  View,
  type LayoutChangeEvent,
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
import {
  heightKey,
  readHeight,
  writeHeight,
  type MeasuredSize,
} from "./heightCache.js";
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
  composerStyle?: AIElementProps<unknown>["composerStyle"];
  attachKind?: AIElementProps<unknown>["attachKind"];
  style?: StyleProp<ViewStyle>;
  onLayout?: ((event: LayoutChangeEvent) => void) | undefined;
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
    composerStyle,
    attachKind,
  }: AIElementProps<T>) {
    const propsJson = useMemo(() => JSON.stringify(data), [data]);
    const themeJson = useMemo(
      () =>
        theme === undefined || typeof theme === "string"
          ? theme
          : JSON.stringify(theme),
      [theme],
    );
    const cacheKey = useMemo(
      () =>
        sizing === "intrinsic"
          ? heightKey(element, `${propsJson}${composerStyle ?? ""}`, themeJson)
          : undefined,
      [sizing, propsJson, themeJson, composerStyle],
    );

    // The content height the native view measured. iOS is sized by this alone;
    // Android also writes it to its own Yoga node. Until the first measurement
    // it may start from the cache, valid only at `cachedWidth`.
    const [size, setSize] = useState<
      { height: number; cachedWidth?: number } | undefined
    >(() => {
      const cached =
        cacheKey === undefined ? undefined : readHeight(cacheKey);
      return cached && { height: cached.height, cachedWidth: cached.width };
    });
    // Data can change without changing the size, and then nothing is reported.
    const measured = useRef<MeasuredSize>(undefined);
    useLayoutEffect(() => {
      if (cacheKey !== undefined && measured.current) {
        writeHeight(cacheKey, measured.current);
      }
    }, [cacheKey]);

    const NativeView = getElementView();
    if (!NativeView) return <View style={style} />;

    const sizingStyle =
      sizing === "fill"
        ? { flex: 1 }
        : size === undefined
          ? undefined
          : { height: size.height };
    const fromCache =
      sizing === "intrinsic" && size?.cachedWidth !== undefined;

    return (
      <NativeView
        // Android keeps the measured height on its Yoga node, so remount when
        // the sizing mode changes.
        key={sizing}
        element={element}
        propsJson={propsJson}
        theme={themeJson}
        sizing={sizing}
        composerStyle={composerStyle}
        attachKind={attachKind}
        style={[sizingStyle, style]}
        onLayout={
          fromCache
            ? (event) => {
                const { width } = event.nativeEvent.layout;
                setSize((current) =>
                  current?.cachedWidth !== undefined &&
                  Math.abs(current.cachedWidth - width) > 1
                    ? undefined
                    : current,
                );
              }
            : undefined
        }
        onElementEvent={(event) =>
          onEvent?.(parseElementEvent(event.nativeEvent))
        }
        onContentSize={(event) => {
          if (cacheKey === undefined) return;
          const height = parseContentHeight(event.nativeEvent);
          if (height === undefined) return;
          const { width } = event.nativeEvent;
          if (width > 0) {
            measured.current = { width, height };
            writeHeight(cacheKey, measured.current);
          }
          setSize((current) =>
            current?.height === height && current.cachedWidth === undefined
              ? current
              : { height },
          );
        }}
      />
    );
  }
  Element.displayName = displayName;
  return Element;
}
