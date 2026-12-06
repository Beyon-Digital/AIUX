# Element libraries

AIUX ships one set of 21 AI interface elements for four platforms: web,
SwiftUI, Jetpack Compose and Expo. Each element takes a serialisable data model
and reports interactions as `{ action, payload }`. The host decides what an
action means. The data contract is
[`adapters/shared/src/elements.ts`](../../adapters/shared/src/elements.ts), the
visual and behaviour spec is [`design/elements/SPEC.md`](../../design/elements/SPEC.md),
and the decision is [ADR 0009](../adr/0009-element-libraries.md). The element
libraries do not depend on the Rust core. The session-driven `AIConversation`
maps protocol parts onto the same elements; see
[streaming and sessions](guides/streaming-and-sessions.md).

## Guides

Read these in order the first time, then use them as reference.

| Guide | What it covers |
| --- | --- |
| [Getting started](guides/getting-started.md) | Install, and a first working screen on each platform |
| [Composing](guides/composing.md) | Data views, composable parts and how to lay out a screen |
| [Events and actions](guides/events-and-actions.md) | Every action, its payload, what the host should do, handler examples |
| [Streaming and sessions](guides/streaming-and-sessions.md) | Building element data from a stream, or using the session core |
| [Theming](guides/theming.md) | Colour roles per platform, dark mode, composer glass |
| [Motion](guides/motion.md) | Default timings, reduced motion, turning motion off or changing it |
| [Accessibility](guides/accessibility.md) | What the elements guarantee, and what the host must provide |
| [Security](guides/security.md) | Trust model, literal text, images, URLs, approvals, known gaps |

## Components

Each element has its own page. The page lists the data model, the events it
emits and the platform names.

| Group | Element | Page |
| --- | --- | --- |
| Conversation | `chat` | [components/chat.md](components/chat.md) |
| Conversation | `message` | [components/message.md](components/message.md) |
| Conversation | `prompt-input` | [components/prompt-input.md](components/prompt-input.md) |
| Conversation | `suggestion` | [components/suggestion.md](components/suggestion.md) |
| Reasoning and process | `reasoning` | [components/reasoning.md](components/reasoning.md) |
| Reasoning and process | `chain-of-thought` | [components/chain-of-thought.md](components/chain-of-thought.md) |
| Reasoning and process | `plan` | [components/plan.md](components/plan.md) |
| Reasoning and process | `task` | [components/task.md](components/task.md) |
| Reasoning and process | `queue` | [components/queue.md](components/queue.md) |
| Reasoning and process | `subagent` | [components/subagent.md](components/subagent.md) |
| Tools and results | `tool` | [components/tool.md](components/tool.md) |
| Tools and results | `terminal` | [components/terminal.md](components/terminal.md) |
| Tools and results | `test-results` | [components/test-results.md](components/test-results.md) |
| Tools and results | `stack-trace` | [components/stack-trace.md](components/stack-trace.md) |
| Tools and results | `confirmation` | [components/confirmation.md](components/confirmation.md) |
| Tools and results | `checkpoint` | [components/checkpoint.md](components/checkpoint.md) |
| Context and sources | `context` | [components/context.md](components/context.md) |
| Context and sources | `inline-citation` | [components/inline-citation.md](components/inline-citation.md) |
| Context and sources | `sources` | [components/sources.md](components/sources.md) |
| Context and sources | `file-tree` | [components/file-tree.md](components/file-tree.md) |
| Context and sources | `model-selector` | [components/model-selector.md](components/model-selector.md) |

## API reference

- [Generated element reference](reference/README.md): signatures and events for
  each element, generated from source. Do not edit it.
- [Primitives, theme, tokens and motion](reference/primitives.md): the shared
  building blocks, also generated.

## Platforms

- [Web](web.md): data views, composable parts, styling
- [SwiftUI](swiftui.md): data views, composable parts, theme, events
- [Compose](compose.md): data views, composables, theme
- [Expo](expo.md): native element views, props, sizing
- [Migration to 0.3](migration-0.3.md): changes from the earlier renderers, and in
  0.3.1 and 0.3.2

## Status and release

- The elements ship from release `0.3.0`. Web and Expo are published to npm under
  the `@beyond-digital` scope on the `latest` tag.
- SwiftUI and Compose ship as bundles on the
  [GitHub release](https://github.com/Beyon-Digital/AIUX/releases/tag/v0.3.2):
  a local Swift package and a local Maven repository. They are not on Maven
  Central or a Swift package registry. See
  [installation](../integration/install.md).
- Expo iOS and Android apps were built and run on a simulator and an emulator.
  Element views have not been run on physical devices, and screen readers have
  not been checked.
- Element galleries run on simulators and emulators (see
  [getting started](guides/getting-started.md#run-the-galleries)).

## Contributing

Docs for this area follow [CONTRIBUTING-docs.md](CONTRIBUTING-docs.md). The
API reference is generated, and tagged examples are compiled.
