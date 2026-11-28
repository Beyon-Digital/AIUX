import type { StepStatus, TaskData } from "@beyond-digital/aiux-protocol-types/elements";
import { FileTextIcon, SearchIcon } from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import { Badge } from "../components/ui/badge.js";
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

export type TaskPresentation = {
  title: string;
  status?: "running" | "error" | "pending" | undefined;
  /** Open while running or pending, unless the data says otherwise. */
  autoOpen: boolean;
};

/** Trace status for a step. Unknown statuses read as pending. */
function getLineStatus(status: StepStatus): "running" | "error" | "pending" | undefined {
  switch (status) {
    case "complete":
      return undefined;
    case "running":
      return "running";
    case "error":
      return "error";
    default:
      return "pending";
  }
}

/** Title, trace status and default open state for a task list. */
export function getTaskPresentation(data: TaskData): TaskPresentation {
  const status = getLineStatus(data.status);
  return {
    title: data.title,
    ...(status ? { status } : {}),
    autoOpen: data.defaultOpen ?? (data.status === "running" || data.status === "pending"),
  };
}

export type TaskProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean | undefined;
};

export function Task({ autoOpen = false, className, ...props }: TaskProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="task"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type TaskHeaderProps = Omit<ComponentProps<typeof TraceLine>, "title" | "status"> & {
  title: ReactNode;
  status?: "running" | "error" | "pending" | undefined;
};

export function TaskHeader({ title, status, children, ...props }: TaskHeaderProps) {
  return (
    <TraceCollapsibleTrigger>
      <TraceLine {...props} {...(status ? { status } : {})}>
        <TraceTitle>{title}</TraceTitle>
        {children}
      </TraceLine>
    </TraceCollapsibleTrigger>
  );
}

export function TaskContent({
  className,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  return (
    <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props} />
  );
}

export type TaskItemProps = Omit<ComponentProps<"div">, "title"> & {
  title: ReactNode;
  status: StepStatus;
  icon?: "none" | "search" | "file" | undefined;
  files?: string[] | undefined;
};

/** One line of the list, with its files as badges beneath. */
export function TaskItem({
  title,
  status,
  icon = "none",
  files,
  className,
  ...props
}: TaskItemProps) {
  const lineStatus = getLineStatus(status);
  const Icon = icon === "search" ? SearchIcon : icon === "file" ? FileTextIcon : null;

  return (
    <div data-slot="task-item" className={cn("flex flex-col gap-1", className)} {...props}>
      <TraceLine {...(lineStatus ? { status: lineStatus } : {})}>
        {Icon ? (
          <TraceIcon>
            <Icon />
          </TraceIcon>
        ) : null}
        <TraceTitle>{title}</TraceTitle>
      </TraceLine>
      {files && files.length > 0 ? (
        <div className={cn("flex flex-wrap gap-1", Icon ? "pl-6" : undefined)}>
          {files.map((file) => (
            <Badge key={file} variant="outline" className="max-w-full truncate" title={file}>
              {file}
            </Badge>
          ))}
        </div>
      ) : null}
    </div>
  );
}

/** A task list drawn from data. Open while it runs; the reader's toggle wins. */
export function TaskView({ data, className }: ElementViewProps<TaskData>) {
  const { title, status, autoOpen } = getTaskPresentation(data);

  return (
    <Task autoOpen={autoOpen} className={className}>
      <TaskHeader title={title} status={status} />
      <TaskContent>
        {data.items.map((item) => (
          <TaskItem
            key={item.id}
            title={item.title}
            status={item.status}
            icon={item.icon}
            files={item.files}
          />
        ))}
      </TaskContent>
    </Task>
  );
}
