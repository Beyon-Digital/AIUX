import type { PlanData, StepStatus } from "@beyond-digital/aiux-protocol-types/elements";
import {
  type LucideIcon,
  CircleCheckIcon,
  CircleDotIcon,
  CircleIcon,
  CircleXIcon,
  RouteIcon,
} from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceDescription,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import type { ElementViewProps } from "./shared.js";

export type PlanPresentation = {
  title: string;
  /** "N of M done", counting complete steps. */
  description: string;
  /** "running" while the plan streams; absent once it settles. */
  status?: "running" | undefined;
};

/** Title, progress and trace status for a plan. */
export function getPlanPresentation(data: PlanData): PlanPresentation {
  const total = data.steps.length;
  const done = data.steps.filter((step) => step.status === "complete").length;
  return {
    title: `Plan: ${data.title}`,
    description: `${done} of ${total} done`,
    ...(data.streaming === true ? { status: "running" as const } : {}),
  };
}

/** Icon and trace status for one step. Unknown statuses read as pending. */
function getStepPresentation(status: StepStatus): {
  icon: LucideIcon;
  status?: "running" | "error" | "pending";
} {
  switch (status) {
    case "complete":
      return { icon: CircleCheckIcon };
    case "running":
      return { icon: CircleDotIcon, status: "running" };
    case "error":
      return { icon: CircleXIcon, status: "error" };
    default:
      return { icon: CircleIcon, status: "pending" };
  }
}

export type PlanProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean | undefined;
};

export function Plan({ autoOpen = true, className, ...props }: PlanProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="plan"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type PlanHeaderProps = Omit<ComponentProps<typeof TraceLine>, "title" | "status"> & {
  title: ReactNode;
  description?: ReactNode | undefined;
  status?: "running" | undefined;
};

export function PlanHeader({ title, description, status, children, ...props }: PlanHeaderProps) {
  return (
    <TraceCollapsibleTrigger>
      <TraceLine {...props} {...(status ? { status } : {})}>
        <TraceIcon>
          <RouteIcon />
        </TraceIcon>
        <TraceTitle>{title}</TraceTitle>
        {description !== undefined && description !== null ? (
          <TraceDescription>{description}</TraceDescription>
        ) : null}
        {children}
      </TraceLine>
    </TraceCollapsibleTrigger>
  );
}

export function PlanDescription({ className, ...props }: ComponentProps<"p">) {
  return (
    <p
      data-slot="plan-description"
      className={cn("text-sm text-muted-foreground", className)}
      {...props}
    />
  );
}

export function PlanContent({
  className,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  return (
    <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props} />
  );
}

export type PlanStepProps = Omit<ComponentProps<"div">, "title"> & {
  title: ReactNode;
  status: StepStatus;
  detail?: string | undefined;
};

export function PlanStep({ title, status, detail, className, ...props }: PlanStepProps) {
  const { icon: Icon, status: lineStatus } = getStepPresentation(status);

  return (
    <div
      data-slot="plan-step"
      className={cn("flex flex-col gap-1", className)}
      {...props}
    >
      <TraceLine {...(lineStatus ? { status: lineStatus } : {})}>
        <TraceIcon>
          <Icon />
        </TraceIcon>
        <TraceTitle>{title}</TraceTitle>
      </TraceLine>
      {detail ? (
        <p data-slot="plan-step-detail" className="pl-6 text-sm text-muted-foreground">
          {detail}
        </p>
      ) : null}
    </div>
  );
}

/** A plan drawn from data. Open by default; the reader's toggle wins. */
export function PlanView({ data, className }: ElementViewProps<PlanData>) {
  const { title, description, status } = getPlanPresentation(data);

  return (
    <Plan autoOpen={data.defaultOpen ?? true} className={className}>
      <PlanHeader title={title} description={description} status={status} />
      <PlanContent>
        {data.description ? <PlanDescription>{data.description}</PlanDescription> : null}
        {data.steps.map((step) => (
          <PlanStep key={step.id} title={step.title} status={step.status} detail={step.detail} />
        ))}
      </PlanContent>
    </Plan>
  );
}
