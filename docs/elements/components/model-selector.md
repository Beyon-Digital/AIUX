# Model selector

A ghost button that shows the current model, opening a menu of models grouped by provider, with an optional effort menu.

[Data and API reference](../reference/model-selector.md) · [All elements](../README.md)

## When to use

Use `model-selector` to let the reader choose a model and, optionally, a reasoning effort. Inside a composer it appears in the prompt input's footer, driven by `modelSelector` on the prompt data. Use it on its own only for a picker outside a composer.

The element does not store the choice. It emits `aiux.model.select` or `aiux.effort.select`, and the host sends the new value with the next message.

## Quick start

### Web

`ModelSelectorView` takes the data and an `onEvent` handler. Pass `disabled` to turn off both menus.

```tsx check
import type { ElementEvent, ModelSelectorData } from "@beyond-digital/aiux-protocol-types/elements";
import { ModelSelectorView } from "@beyond-digital/aiux-web/elements";

declare function storeModel(modelId: string): void;
declare function storeEffort(effortId: string): void;

const models: ModelSelectorData = {
  models: [
    { id: "fast-1", name: "Fast", provider: "Acme AI", description: "Quick replies for small edits" },
    { id: "deep-1", name: "Deep", provider: "Acme AI", description: "Longer reasoning for hard bugs" },
    { id: "local-7b", name: "Local 7B", provider: "On device" },
  ],
  selectedModelId: "fast-1",
  efforts: [
    { id: "low", label: "Low" },
    { id: "medium", label: "Medium" },
    { id: "high", label: "High" },
  ],
  selectedEffortId: "medium",
};

export function Picker() {
  function onEvent(event: ElementEvent) {
    switch (event.action) {
      case "aiux.model.select":
        storeModel(String(event.payload.modelId ?? ""));
        break;
      case "aiux.effort.select":
        storeEffort(String(event.payload.effortId ?? ""));
        break;
    }
  }

  return <ModelSelectorView data={models} onEvent={onEvent} />;
}
```

### SwiftUI

`AIEModelSelectorView` draws the model menu and, when the data has efforts, the effort menu. It renders nothing without models.

```swift check
import SwiftUI
import AIUXElements

struct ModelPicker: View {
    static let models = AIEModelSelectorData(
        models: [
            AIEModelOptionData(id: "fast-1", name: "Fast", provider: "Acme AI", description: "Quick replies for small edits"),
            AIEModelOptionData(id: "deep-1", name: "Deep", provider: "Acme AI", description: "Longer reasoning for hard bugs"),
            AIEModelOptionData(id: "local-7b", name: "Local 7B", provider: "On device"),
        ],
        selectedModelId: "fast-1",
        efforts: [
            AIEEffortOptionData(id: "low", label: "Low"),
            AIEEffortOptionData(id: "medium", label: "Medium"),
            AIEEffortOptionData(id: "high", label: "High"),
        ],
        selectedEffortId: "medium"
    )

    let onEvent: AIEEventHandler

    var body: some View {
        AIEModelSelectorView(data: ModelPicker.models, onEvent: onEvent)
    }
}
```

### Compose

`AIEModelSelectorView` is the data view. The menus use native radio choices.

```kotlin check
import aiux.elements.elements.AIEModelSelectorView
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEModelEffortData
import aiux.elements.model.AIEModelOptionData
import aiux.elements.model.AIEModelSelectorData
import androidx.compose.runtime.Composable

val pickerData = AIEModelSelectorData(
    models = listOf(
        AIEModelOptionData(id = "fast-1", name = "Fast", provider = "Acme AI", description = "Quick replies for small edits"),
        AIEModelOptionData(id = "deep-1", name = "Deep", provider = "Acme AI", description = "Longer reasoning for hard bugs"),
        AIEModelOptionData(id = "local-7b", name = "Local 7B", provider = "On device"),
    ),
    selectedModelId = "fast-1",
    efforts = listOf(
        AIEModelEffortData(id = "low", label = "Low"),
        AIEModelEffortData(id = "medium", label = "Medium"),
        AIEModelEffortData(id = "high", label = "High"),
    ),
    selectedEffortId = "medium",
)

@Composable
fun Picker(onEvent: (AIEEvent) -> Unit) {
    AIEModelSelectorView(data = pickerData, onEvent = onEvent)
}
```

### Expo

`AIModelSelector` takes the same data and events.

```tsx check
import { View } from "react-native";
import { AIModelSelector } from "@beyond-digital/aiux-expo/elements";
import type { ElementEvent, ModelSelectorData } from "@beyond-digital/aiux-expo/elements";

declare function storeModel(modelId: string): void;

const models: ModelSelectorData = {
  models: [
    { id: "fast-1", name: "Fast", provider: "Acme AI" },
    { id: "deep-1", name: "Deep", provider: "Acme AI" },
  ],
  selectedModelId: "fast-1",
};

export function Picker() {
  return (
    <View>
      <AIModelSelector
        data={models}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.model.select") storeModel(String(event.payload.modelId ?? ""));
        }}
      />
    </View>
  );
}
```

## Composing with slot components

### SwiftUI

`AIEModelSelector` is the single menu behind a ghost button. Build the groups yourself when the menu comes from somewhere other than the data.

```swift check
import SwiftUI
import AIUXElements

struct ModelMenu: View {
    let onSelect: (String) -> Void

    static let groups = [
        AIEMenuGroup(
            label: "Acme AI",
            items: [
                AIEMenuItem(id: "fast-1", label: "Fast", selected: true),
                AIEMenuItem(id: "deep-1", label: "Deep", selected: false),
            ]
        ),
    ]

    var body: some View {
        AIEModelSelector(
            title: "Fast",
            accessibilityLabel: "Model: Fast",
            groups: ModelMenu.groups,
            onSelect: onSelect
        )
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEModelSelector
import aiux.elements.primitives.AIEMenuGroup
import aiux.elements.primitives.AIEMenuItem
import androidx.compose.runtime.Composable

@Composable
fun ModelMenu(onSelect: (String) -> Unit) {
    val groups = listOf(
        AIEMenuGroup(
            label = "Acme AI",
            items = listOf(
                AIEMenuItem(id = "fast-1", label = "Fast", selected = true),
                AIEMenuItem(id = "deep-1", label = "Deep", selected = false),
            ),
        ),
    )

    AIEModelSelector(
        title = "Fast",
        groups = groups,
        onSelect = onSelect,
        accessibilityLabel = "Model: Fast",
    )
}
```

## States

| State | What the reader sees |
| --- | --- |
| Default | The selected model's name and a chevron on the button. Effort, when present, is a second button. |
| No efforts | Only the model menu. |
| Menu open | Models grouped by provider. The selected model has a radio check. |
| No models | Nothing is drawn. |
| Disabled | Both menus are inert. The button keeps its label. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.model.select` | `modelId` | Store the model for the next message. Update `selectedModelId` in the data. |
| `aiux.effort.select` | `effortId` | Store the effort for the next message. Update `selectedEffortId` in the data. |

The element does not change the selection on its own. Until the host sends new data, the button shows the old choice.

## Behaviour and accessibility

- The trigger is a ghost button with the model name visible, so the choice is not conveyed by colour alone.
- Menus are native system menus on SwiftUI and Compose, and standard dropdown menus on the web. Each menu item is a radio choice with a check on the current one.
- Pass `accessibilityLabel` on SwiftUI and Compose to name the button for screen readers, for example "Model: Fast".
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

[Full API reference](../reference/model-selector.md)
