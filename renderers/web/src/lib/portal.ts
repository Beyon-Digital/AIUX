import { createContext, useContext } from "react";

/**
 * Where overlays (popover, hover card, menu, tooltip) are portalled. A themed
 * root provides itself so overlays inherit its variables; otherwise they go to
 * `document.body`.
 */
export const PortalContainerContext = createContext<HTMLElement | null>(null);

export function usePortalContainer(): HTMLElement | null {
  return useContext(PortalContainerContext);
}
