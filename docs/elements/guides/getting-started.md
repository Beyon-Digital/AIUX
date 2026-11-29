# Getting started

This guide gets one element screen running on each platform. Read
[the index](../README.md) for what exists and how it is distributed.

## Pick a platform

| Platform | Install | Minimum | First view |
| --- | --- | --- | --- |
| Web | `@beyond-digital/aiux-web` | React 19 | `ChatView` |
| SwiftUI | `AIUXElements` product | iOS 18, macOS 15 | `AIEChatView` |
| Compose | `in.beyondigital.aiux:elements` | `minSdk` 24 | `AIEChatView` |
| Expo | `@beyond-digital/aiux-expo` | Expo SDK 57, React Native 0.86 | `AIChat` |

Every first screen below renders a short conversation with a composer. The
host code sends the message somewhere; no backend is included.

## Web

Install the renderer and React 19:

```sh
pnpm add @beyond-digital/aiux-web@0.3.1 react@19 react-dom@19
```

Import the stylesheet once, then the element views. The parent of `ChatView`
needs a height, because the conversation scrolls inside it.

```tsx check
import "@beyond-digital/aiux-web/styles.css";
import type { ChatData, ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";
import { ChatView } from "@beyond-digital/aiux-web/elements";

const chat: ChatData = {
  messages: [
    { id: "m1", role: "user", text: "Summarise the release notes." },
    { id: "m2", role: "assistant", text: "Three changes: **faster sync**, an export, and fixes." },
  ],
  input: { placeholder: "Send a message", status: "ready" },
};

function sendToModel(text: string): void {
  void text;
}

export function FirstScreen() {
  function onEvent(event: ElementEvent) {
    if (event.action === "aiux.composer.send") {
      sendToModel(String(event.payload.text ?? ""));
    }
  }

  return (
    <div style={{ height: "100dvh" }}>
      <ChatView data={chat} onEvent={onEvent} />
    </div>
  );
}
```

`ChatView` is stateless about the conversation. Keep `chat` in your own state
and replace it when something changes. See
[streaming and sessions](streaming-and-sessions.md) for how to keep it up to date.

## SwiftUI

Download `aiux-swift-package.tar.gz` from the
[release](https://github.com/Beyon-Digital/AIUX/releases/tag/v0.3.1), extract it
into `Vendor/AIUX`, and link the `AIUXElements` product. The
element library has no dependency on the Rust core, so you do not need
`AIUXSwiftUI` unless you use the session-driven `AIConversation`.

```swift
// Package.swift
dependencies: [
    .package(path: "Vendor/AIUX"),
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "AIUXElements", package: "AIUX"),
    ]),
]
```

Your app's deployment target must be iOS 18 or macOS 15 or later. The first
screen decodes the protocol JSON with `JSONDecoder`, because the data models are
`Codable` and do not all have public initialisers.

```swift check
import SwiftUI
import AIUXElements

struct FirstScreen: View {
    private static let chat: AIEChatData = {
        let json = """
        {
          "messages": [
            { "id": "m1", "role": "user", "text": "Summarise the release notes." },
            { "id": "m2", "role": "assistant", "text": "Three changes: **faster sync**, an export, and fixes." }
          ],
          "input": { "placeholder": "Send a message", "status": "ready" }
        }
        """
        return (try? JSONDecoder().decode(AIEChatData.self, from: Data(json.utf8))) ?? AIEChatData()
    }()

    var body: some View {
        AIEChatView(data: Self.chat, onEvent: { event in
            if event.action == "aiux.composer.send" {
                sendToModel(event.payload["text"])
            }
        })
    }

    private func sendToModel(_ value: AIEJSONValue?) {
        if case .string(let text)? = value {
            _ = text
        }
    }
}
```

`AIEChatView` lays out the composer under the conversation. Give it the space
of a full screen, or put it in a `VStack` that fills the safe area. Use
`.id(conversationID)` on it when the conversation changes, so scroll position and
the draft do not carry over.

## Compose

Download `aiux-android-maven.tar.gz` from the
[release](https://github.com/Beyon-Digital/AIUX/releases/tag/v0.3.1), extract it
into `Vendor/AIUX`, and add `maven { url = uri("Vendor/AIUX/maven") }` to your
repositories alongside Google and Maven Central. The library brings its own
Compose BOM and `kotlinx-serialization-json`.

```kotlin
implementation("in.beyondigital.aiux:elements:0.3.1")
```

From a source checkout, use `implementation(project(":renderers:compose-elements"))`
instead.

The first screen decodes the protocol JSON with kotlinx serialization. Unknown
keys are ignored, so newer producers do not break older screens.

```kotlin check
import aiux.elements.elements.AIEChatView
import aiux.elements.model.AIEChatData
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import kotlinx.serialization.json.Json

private const val CHAT_JSON = """{"messages":[{"id":"m1","role":"user","text":"Summarise the release notes."},{"id":"m2","role":"assistant","text":"Three changes: **faster sync**, an export, and fixes."}],"input":{"placeholder":"Send a message","status":"ready"}}"""

@Composable
fun FirstScreen() {
    val chat = remember {
        Json { ignoreUnknownKeys = true }.decodeFromString<AIEChatData>(CHAT_JSON)
    }
    AIEChatView(data = chat, modifier = Modifier)
}
```

`AIEChatView` scrolls its own content, so give it a bounded size with
`Modifier.fillMaxSize()` or a `weight(1f)` in a column.

## Expo

Install the bridge and let Expo align the versions:

```sh
npx expo install @beyond-digital/aiux-expo@0.3.1
npx expo prebuild
```

Element views are native. Expo Go cannot load them, so run a development build
(`npx expo run:ios` or `npx expo run:android`). See [Expo](../expo.md).

The first screen uses the `AIChat` element view, which fills its parent. Give the
parent a height, and key it by conversation.

```tsx check
import { View } from "react-native";
import { AIChat } from "@beyond-digital/aiux-expo/elements";
import type { ChatData, ElementEvent } from "@beyond-digital/aiux-expo/elements";

const chat: ChatData = {
  messages: [{ id: "m1", role: "user", text: "Summarise the release notes." }],
  input: { placeholder: "Send a message", status: "ready" },
};

function sendToModel(text: string): void {
  void text;
}

export function FirstScreen() {
  return (
    <View style={{ flex: 1 }}>
      <AIChat
        key="conversation-1"
        data={chat}
        onEvent={(event: ElementEvent) => {
          if (event.action === "aiux.composer.send") {
            sendToModel(String(event.payload.text ?? ""));
          }
        }}
      />
    </View>
  );
}
```

### Web setup for Expo

Expo can render the same elements in the browser. Install the optional peers
and let Metro treat the wasm core as an asset:

```sh
npx expo install @beyond-digital/aiux-web react-dom
```

```js
// metro.config.js
const { getDefaultConfig } = require("expo/metro-config");

const config = getDefaultConfig(__dirname);
config.resolver.assetExts.push("wasm");

module.exports = config;
```

The same `@beyond-digital/aiux-expo/elements` import resolves to the web
elements on web. `react-dom` must match your React version (19).

## Run the galleries

Each platform has a gallery that renders every element with sample data. Use
them to check the look and your own theme before you write screens.

- **Web:** build the web package, then start the gallery from `examples/web`:

  ```sh
  pnpm --filter @beyond-digital/aiux-web run build
  cd examples/web
  pnpm exec vite --mode gallery
  ```

- **Android:** from the repository root,
  `./gradlew :examples:android-gallery:installDebug`.
- **iOS:** open `examples/ios-native/Gallery/AIUXGallery.xcodeproj` in Xcode and
  run the `AIUXGallery` target on an iOS 18 or later simulator.
- **Expo:** from `examples/expo`, run `pnpm ios` or `pnpm android`, then
  `pnpm start`. Turn on "show element gallery" in the app.

## Next steps

- [Composing](composing.md): choose between data views and composable parts.
- [Events and actions](events-and-actions.md): handle what the elements report.
- [Streaming and sessions](streaming-and-sessions.md): feed the views from a live stream.
