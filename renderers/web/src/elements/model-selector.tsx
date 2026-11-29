import type { ModelSelectorData } from "@beyond-digital/aiux-protocol-types/elements";
import { ChevronDownIcon } from "lucide-react";
import type { ComponentProps, ReactNode } from "react";
import { Button } from "../components/ui/button.js";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuGroup,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuTrigger,
} from "../components/ui/dropdown-menu.js";
import { cn } from "../lib/utils.js";
import { emit, type ElementViewProps } from "./shared.js";

type Model = ModelSelectorData["models"][number];

export type ModelSelectorPresentation = {
  /** The selected model's name, or "Select model". */
  title: string;
  /** Models by provider, in order of first appearance. */
  groups: { provider?: string; models: Model[] }[];
  /** Present only when there are efforts to choose from. */
  effortTitle?: string;
};

export function getModelSelectorPresentation(data: ModelSelectorData): ModelSelectorPresentation {
  const byProvider = new Map<string, Model[]>();
  for (const model of data.models) {
    const key = model.provider ?? "";
    byProvider.set(key, [...(byProvider.get(key) ?? []), model]);
  }

  const title = data.models.find((m) => m.id === data.selectedModelId)?.name ?? "Select model";
  const groups = [...byProvider].map(([provider, models]) => ({
    ...(provider ? { provider } : {}),
    models,
  }));
  if (!data.efforts?.length) return { title, groups };

  const effort = data.efforts.find((e) => e.id === data.selectedEffortId);
  return { title, groups, effortTitle: effort?.label ?? "Select effort" };
}

/** Root of one menu: the model menu, or the effort menu. */
export function ModelSelector(props: ComponentProps<typeof DropdownMenu>) {
  return <DropdownMenu {...props} />;
}

/** Ghost button showing the current choice. */
export function ModelSelectorTrigger({
  className,
  children,
  ...props
}: Omit<ComponentProps<typeof Button>, "asChild">) {
  return (
    <DropdownMenuTrigger asChild>
      <Button
        type="button"
        variant="ghost"
        size="sm"
        data-slot="model-selector-trigger"
        className={cn("aie max-w-full min-w-0", className)}
        {...props}
      >
        <span className="truncate">{children}</span>
        <ChevronDownIcon aria-hidden="true" />
      </Button>
    </DropdownMenuTrigger>
  );
}

export function ModelSelectorContent({
  className,
  ...props
}: ComponentProps<typeof DropdownMenuContent>) {
  return (
    <DropdownMenuContent
      data-slot="model-selector-content"
      className={cn("w-auto max-w-72 min-w-48", className)}
      {...props}
    />
  );
}

/** Holds the selected value across every group in a menu. */
export function ModelSelectorRadioGroup(
  props: ComponentProps<typeof DropdownMenuRadioGroup>,
) {
  return <DropdownMenuRadioGroup {...props} />;
}

export function ModelSelectorGroup({
  heading,
  children,
  ...props
}: ComponentProps<typeof DropdownMenuGroup> & { heading?: ReactNode }) {
  return (
    <DropdownMenuGroup {...props}>
      {heading ? <DropdownMenuLabel>{heading}</DropdownMenuLabel> : null}
      {children}
    </DropdownMenuGroup>
  );
}

export function ModelSelectorItem({
  description,
  children,
  ...props
}: ComponentProps<typeof DropdownMenuRadioItem> & { description?: string | undefined }) {
  return (
    <DropdownMenuRadioItem {...props}>
      <span className="flex min-w-0 flex-col wrap-anywhere">
        <span>{children}</span>
        {description ? (
          <span className="text-xs text-muted-foreground">{description}</span>
        ) : null}
      </span>
    </DropdownMenuRadioItem>
  );
}

export type ModelSelectorViewProps = ElementViewProps<ModelSelectorData> & {
  disabled?: boolean | undefined;
};

/** The model menu and, when the data has efforts, the effort menu. */
export function ModelSelectorView({
  data,
  onEvent,
  disabled = false,
  className,
}: ModelSelectorViewProps) {
  if (data.models.length === 0) return null;
  const { title, groups, effortTitle } = getModelSelectorPresentation(data);

  return (
    <div
      data-slot="model-selector"
      className={cn("aie flex min-w-0 flex-wrap items-center gap-1", className)}
    >
      <ModelSelector>
        <ModelSelectorTrigger aria-label={`Model: ${title}`} disabled={disabled}>
          {title}
        </ModelSelectorTrigger>
        <ModelSelectorContent>
          <ModelSelectorRadioGroup
            value={data.selectedModelId}
            onValueChange={(modelId) => emit(onEvent, "aiux.model.select", { modelId })}
          >
            {groups.map((group) => (
              <ModelSelectorGroup key={group.provider ?? ""} heading={group.provider}>
                {group.models.map((model) => (
                  <ModelSelectorItem
                    key={model.id}
                    value={model.id}
                    description={model.description}
                  >
                    {model.name}
                  </ModelSelectorItem>
                ))}
              </ModelSelectorGroup>
            ))}
          </ModelSelectorRadioGroup>
        </ModelSelectorContent>
      </ModelSelector>
      {effortTitle === undefined ? null : (
        <ModelSelector>
          <ModelSelectorTrigger aria-label={`Effort: ${effortTitle}`} disabled={disabled}>
            {effortTitle}
          </ModelSelectorTrigger>
          <ModelSelectorContent>
            <ModelSelectorRadioGroup
              value={data.selectedEffortId ?? ""}
              onValueChange={(effortId) => emit(onEvent, "aiux.effort.select", { effortId })}
            >
              <ModelSelectorGroup heading="Effort">
                {data.efforts?.map((effort) => (
                  <ModelSelectorItem key={effort.id} value={effort.id}>
                    {effort.label}
                  </ModelSelectorItem>
                ))}
              </ModelSelectorGroup>
            </ModelSelectorRadioGroup>
          </ModelSelectorContent>
        </ModelSelector>
      )}
    </div>
  );
}
