import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import { PortalContainerContext } from "@beyond-digital/aiux-web/elements";
import { useEffect, useState, type ComponentType, type CSSProperties } from "react";
import { createPortal } from "react-dom";
import { useColorScheme, View } from "react-native";

import type {
  AIElementComponent,
  AIElementProps,
  AIElementSizing,
} from "./types.js";
import { resolveWebTheme } from "./webTheme.js";

// The package compiles without the DOM lib; this is all it needs of it.
declare const document: { readonly body: HTMLElement };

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
    // Overlays portal into a themed node on the body, so they get the element's
    // class and variables and still paint above sibling views: each React Native
    // Web view is its own stacking context.
    const [overlays, setOverlays] = useState<HTMLDivElement | null>(null);
    // The body only exists after mounting, which also keeps hydration matched.
    const [mounted, setMounted] = useState(false);
    useEffect(() => setMounted(true), []);
    // `aie` scopes the stylesheet's reset, text colour and font.
    const rootClass = className ? `aie ${className}` : "aie";
    // Only a filling element is a flex column: an intrinsic one stays a block,
    // so inline triggers keep their own width.
    const rootStyle: CSSProperties = {
      ...(fill
        ? { display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }
        : undefined),
      ...vars,
    };
    return (
      <View style={[fill ? { flex: 1 } : undefined, style]}>
        <PortalContainerContext.Provider value={overlays}>
          <div className={rootClass} style={rootStyle}>
            <ElementDataView data={data} onEvent={onEvent} />
          </div>
        </PortalContainerContext.Provider>
        {mounted
          ? createPortal(
              <div
                ref={setOverlays}
                className={rootClass}
                style={{ display: "contents", ...vars }}
              />,
              document.body,
            )
          : null}
      </View>
    );
  }
  Element.displayName = displayName;
  return Element;
}
