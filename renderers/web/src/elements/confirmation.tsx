import type { ConfirmationData } from "@beyond-digital/aiux-protocol-types/elements";
import { CircleCheckIcon, CircleXIcon } from "lucide-react";
import { TraceIcon, TraceLine, TraceTitle } from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import type { ElementViewProps } from "./shared.js";
import { ToolApproval } from "./tool.jsx";

export type ConfirmationPresentation = {
  title: string;
  approved: boolean;
  /** Running while the approved call has not produced output yet. */
  status?: "running";
};

/** "<label>: <title>", where the label is `resolvedLabel` or Approved / Denied. */
function resolvedTitle(data: ConfirmationData, fallback: string): string {
  const label = data.resolvedLabel ?? fallback;
  return data.title ? `${label}: ${data.title}` : label;
}

/** Trace line for a resolved approval. Unknown and pending states use the question itself. */
export function getConfirmationPresentation(data: ConfirmationData): ConfirmationPresentation | undefined {
  const approved = data.approved !== false;
  switch (data.state) {
    case "approval-responded":
      return approved
        ? { title: resolvedTitle(data, "Approved"), approved, status: "running" }
        : { title: resolvedTitle(data, "Denied"), approved };
    case "output-available":
      return { title: resolvedTitle(data, approved ? "Approved" : "Denied"), approved };
    case "output-denied":
      return { title: resolvedTitle(data, "Denied"), approved: false };
    // approval-requested and unknown states are shown as the approval itself.
    default:
      return undefined;
  }
}

/** A resolved approval as a single trace line. */
export function ConfirmationResult({
  title,
  approved,
  status,
  className,
}: {
  title: string;
  approved: boolean;
  status?: "running" | undefined;
  className?: string | undefined;
}) {
  const Icon = approved ? CircleCheckIcon : CircleXIcon;
  return (
    <TraceLine
      className={cn("aie", className)}
      {...(status ? { status } : {})}
    >
      <TraceIcon>
        <Icon />
      </TraceIcon>
      <TraceTitle>{title}</TraceTitle>
    </TraceLine>
  );
}

/** An approval request as Approve / Deny, or a resolved approval as one trace line. */
export function ConfirmationView({ data, onEvent, className }: ElementViewProps<ConfirmationData>) {
  const resolved = getConfirmationPresentation(data);
  if (!resolved) {
    return (
      <ToolApproval
        key={data.id}
        approvalId={data.id}
        title={data.title}
        description={data.description}
        toolName={data.toolName}
        input={data.input}
        onEvent={onEvent}
        className={className}
      />
    );
  }
  return (
    <ConfirmationResult
      title={resolved.title}
      approved={resolved.approved}
      status={resolved.status}
      className={className}
    />
  );
}
