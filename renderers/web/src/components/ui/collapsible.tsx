"use client"

// Vendored from the shadcn/ui registry (radix-nova/collapsible), MIT. AIUX edits: relative imports,
// lucide icons, design/elements/SPEC.md sizing, motion and portal scoping.
//
// Collapsible motion (SPEC: Collapsible motion). The keyframes and reduced-motion rules live in
// styles/elements.css. Here we only mark content that may animate: `data-motion` is set from the
// first open or close after mount, so content open on first render never animates.

import * as React from "react"
import { Collapsible as CollapsiblePrimitive } from "radix-ui"

type CollapsibleMotion = { open: boolean; armed: boolean }

const CollapsibleMotionContext = React.createContext<CollapsibleMotion>({
  open: false,
  armed: false,
})

function Collapsible({
  open: openProp,
  defaultOpen = false,
  onOpenChange,
  ...props
}: React.ComponentProps<typeof CollapsiblePrimitive.Root>) {
  const [uncontrolledOpen, setUncontrolledOpen] = React.useState(defaultOpen)
  const open = openProp ?? uncontrolledOpen
  const [mountOpen] = React.useState(open)
  const [armedState, setArmedState] = React.useState(false)
  const armed = armedState || open !== mountOpen
  // Sticky once any open or close has happened; the state write re-runs this render before commit.
  if (armed && !armedState) setArmedState(true)

  const value = React.useMemo<CollapsibleMotion>(() => ({ open, armed }), [open, armed])

  return (
    <CollapsibleMotionContext.Provider value={value}>
      <CollapsiblePrimitive.Root
        data-slot="collapsible"
        {...props}
        open={open}
        onOpenChange={(next) => {
          if (openProp === undefined) setUncontrolledOpen(next)
          onOpenChange?.(next)
        }}
      />
    </CollapsibleMotionContext.Provider>
  )
}

function CollapsibleTrigger({
  ...props
}: React.ComponentProps<typeof CollapsiblePrimitive.CollapsibleTrigger>) {
  return (
    <CollapsiblePrimitive.CollapsibleTrigger
      data-slot="collapsible-trigger"
      {...props}
    />
  )
}

function CollapsibleContent({
  ref,
  ...props
}: React.ComponentProps<typeof CollapsiblePrimitive.CollapsibleContent>) {
  const { open, armed } = React.useContext(CollapsibleMotionContext)
  const node = React.useRef<HTMLDivElement | null>(null)
  const wasOpen = React.useRef(open)

  const setRef = React.useCallback(
    (element: HTMLDivElement | null) => {
      node.current = element
      if (typeof ref === "function") ref(element)
      else if (ref) ref.current = element
    },
    [ref]
  )

  // Radix measures the content height only in its own layout effect and applies it on a later
  // render, so keep --radix-collapsible-content-height current here. Radix also pins the animation
  // to none on a content that mounts open; clear that so a later open still animates.
  React.useLayoutEffect(() => {
    const element = node.current
    const changed = wasOpen.current !== open
    wasOpen.current = open
    if (!element || !open) return
    // Never re-measure mid-animation: a growing body must not restart the open animation.
    if (!changed && typeof element.getAnimations === "function" && element.getAnimations().length > 0) {
      return
    }
    const previous = element.style.animationName
    if (changed) element.style.animationName = "none"
    element.style.setProperty(
      "--radix-collapsible-content-height",
      `${element.getBoundingClientRect().height}px`
    )
    if (changed) element.style.animationName = armed ? "" : previous
  })

  return (
    <CollapsiblePrimitive.CollapsibleContent
      ref={setRef}
      data-slot="collapsible-content"
      data-collapsible-content=""
      data-motion={armed ? "" : undefined}
      inert={!open || undefined}
      {...props}
    />
  )
}

export { Collapsible, CollapsibleTrigger, CollapsibleContent }
