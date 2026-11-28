import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import type { ComponentType, CSSProperties } from "react";
import { useColorScheme, View } from "react-native";

import type {
  AIElementComponent,
  AIElementProps,
  AIElementSizing,
} from "./types.js";
import { resolveWebTheme } from "./webTheme.js";

type WebElementView<T> = ComponentType<{
  data: T;
  onEvent?: ((event: ElementEvent) => void) | undefined;
}>;

/** The web counterpart of `createNativeElement`: the DOM element in a View. */
export function createWebElement<T>(
  ElementDataView: WebElementView<T>,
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
    const systemDark = useColorScheme() === "dark";
    const { className, vars } = resolveWebTheme(theme, systemDark);
    const fill = sizing === "fill";
    const rootStyle: CSSProperties = {
      display: "flex",
      flexDirection: "column",
      ...(fill ? { flex: 1, minHeight: 0 } : undefined),
      ...vars,
    };
    return (
      <View style={[fill ? { flex: 1 } : undefined, style]}>
        <div className={className} style={rootStyle}>
          <ElementDataView data={data} onEvent={onEvent} />
        </div>
      </View>
    );
  }
  Element.displayName = displayName;
  return Element;
}
