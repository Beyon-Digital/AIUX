import type { QueueData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  CircleCheckIcon,
  CircleDotIcon,
  CircleIcon,
  ListChecksIcon,
  ListTodoIcon,
  type LucideIcon,
} from "lucide-react";
import type { ComponentProps, ReactNode } from "react";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import type { ElementViewProps } from "./shared.js";

type QueueItemData = QueueData["items"][number];

export type QueueItemPresentation = {
  icon: LucideIcon;
  status?: "running" | undefined;
};

/** Icon and trace status for one item. `in_progress` runs only while streaming. */
export function getQueueItemPresentation(
  item: Pick<QueueItemData, "status">,
  streaming: boolean,
): QueueItemPresentation {
  switch (item.status) {
    case "completed":
      return { icon: CircleCheckIcon };
    case "in_progress":
      return streaming ? { icon: CircleDotIcon, status: "running" } : { icon: CircleDotIcon };
    default:
      return { icon: CircleIcon };
  }
}

/** Splits items into to-do (pending or in progress) and completed, in order. */
export function getQueueSections(items: QueueItemData[]) {
  return {
    todo: items.filter((item) => item.status !== "completed"),
    completed: items.filter((item) => item.status === "completed"),
  };
}

export type QueueProps = ComponentProps<"div">;

export function Queue({ className, ...props }: QueueProps) {
  return (
    <div data-slot="queue" className={cn("aie flex flex-col gap-3", className)} {...props} />
  );
}

export type QueueSectionProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "onOpenChange"
> & {
  title: ReactNode;
  icon: LucideIcon;
  defaultOpen?: boolean | undefined;
};

/** A titled, collapsible group of items. Closed sections keep their reader's choice. */
export function QueueSection({
  title,
  icon: Icon,
  defaultOpen = false,
  children,
  className,
  ...props
}: QueueSectionProps) {
  return (
    <TraceCollapsible
      data-slot="queue-section"
      className={cn("flex w-full min-w-0 flex-col", className)}
      defaultOpen={defaultOpen}
      {...props}
    >
      <TraceCollapsibleTrigger>
        <TraceLine>
          <TraceIcon>
            <Icon />
          </TraceIcon>
          <TraceTitle>{title}</TraceTitle>
        </TraceLine>
      </TraceCollapsibleTrigger>
      <TraceCollapsibleContent className="flex flex-col gap-2">{children}</TraceCollapsibleContent>
    </TraceCollapsible>
  );
}

export type QueueItemProps = Omit<ComponentProps<"div">, "title"> & {
  title: ReactNode;
  status: QueueItemData["status"];
  description?: string | undefined;
  /** The queue is streaming, so `in_progress` shows as running. */
  streaming?: boolean | undefined;
};

/** One queued item. An item with a description expands to show it. */
export function QueueItem({
  title,
  status,
  description,
  streaming = false,
  className,
  ...props
}: QueueItemProps) {
  const { icon: Icon, status: lineStatus } = getQueueItemPresentation({ status }, streaming);
  const line = (
    <TraceLine {...(lineStatus ? { status: lineStatus } : {})}>
      <TraceIcon>
        <Icon />
      </TraceIcon>
      <TraceTitle>{title}</TraceTitle>
    </TraceLine>
  );

  return (
    <div data-slot="queue-item" className={cn("flex flex-col gap-1", className)} {...props}>
      {description ? (
        <TraceCollapsible>
          <TraceCollapsibleTrigger>{line}</TraceCollapsibleTrigger>
          <TraceCollapsibleContent>{description}</TraceCollapsibleContent>
        </TraceCollapsible>
      ) : (
        line
      )}
    </div>
  );
}

/** A to-do list and a completed list. Empty sections are not rendered. */
export function QueueView({ data, className }: ElementViewProps<QueueData>) {
  const streaming = data.streaming === true;
  const { todo, completed } = getQueueSections(data.items);

  const renderItem = (item: QueueItemData) => (
    <QueueItem
      key={item.id}
      title={item.title}
      status={item.status}
      description={item.description}
      streaming={streaming}
    />
  );

  return (
    <Queue className={className}>
      {todo.length > 0 ? (
        <QueueSection title={`${todo.length} to do`} icon={ListTodoIcon} defaultOpen>
          {todo.map(renderItem)}
        </QueueSection>
      ) : null}
      {completed.length > 0 ? (
        <QueueSection title={`${completed.length} completed`} icon={ListChecksIcon}>
          {completed.map(renderItem)}
        </QueueSection>
      ) : null}
    </Queue>
  );
}
