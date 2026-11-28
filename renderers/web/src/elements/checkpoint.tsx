import type { CheckpointData } from "@beyond-digital/aiux-protocol-types/elements";
import { BookmarkIcon } from "lucide-react";
import type { ComponentProps } from "react";
import { Button } from "../components/ui/button.js";
import { Marker, MarkerContent, MarkerIcon } from "../components/ui/marker.js";
import {
  Tooltip,
  TooltipContent,
  TooltipProvider,
  TooltipTrigger,
} from "../components/ui/tooltip.js";
import { cn } from "../lib/utils.js";
import { emit, type ElementViewProps } from "./shared.js";

/** A separator line marking a saved point in the conversation. */
export function Checkpoint({
  className,
  ...props
}: Omit<ComponentProps<typeof Marker>, "variant">) {
  return (
    <Marker
      data-slot="checkpoint"
      variant="separator"
      className={cn("aie", className)}
      {...props}
    />
  );
}

/** The bookmark glyph. Decorative, so it is hidden from assistive technology. */
export function CheckpointIcon(props: ComponentProps<typeof MarkerIcon>) {
  return (
    <MarkerIcon data-slot="checkpoint-icon" {...props}>
      <BookmarkIcon />
    </MarkerIcon>
  );
}

/** Truncates instead of pushing the restore button off narrow screens. */
export function CheckpointLabel({ className, ...props }: ComponentProps<typeof MarkerContent>) {
  return (
    <MarkerContent
      data-slot="checkpoint-label"
      className={cn("truncate group-data-[variant=separator]/marker:flex-initial", className)}
      {...props}
    />
  );
}

/** Outline "Restore" button with a tooltip explaining what it does. */
export function CheckpointRestore({
  className,
  ...props
}: Omit<ComponentProps<typeof Button>, "children">) {
  return (
    <TooltipProvider>
      <Tooltip>
        <TooltipTrigger asChild>
          <Button
            type="button"
            variant="outline"
            size="xs"
            data-slot="checkpoint-restore"
            className={className}
            {...props}
          >
            Restore
          </Button>
        </TooltipTrigger>
        <TooltipContent>Restore to this point</TooltipContent>
      </Tooltip>
    </TooltipProvider>
  );
}

/** A checkpoint separator with a restore action. Restore emits the checkpoint id. */
export function CheckpointView({ data, onEvent, className }: ElementViewProps<CheckpointData>) {
  return (
    <Checkpoint className={className}>
      <CheckpointIcon />
      <CheckpointLabel>{data.label}</CheckpointLabel>
      <CheckpointRestore
        onClick={() => emit(onEvent, "aiux.checkpoint.restore", { checkpointId: data.id })}
      />
    </Checkpoint>
  );
}
