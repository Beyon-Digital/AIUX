# Test results

Summarises a test run as one collapsible row: a title with the counts, and inside it one collapsible group per test file, with each test's status and any error.

## When to use

Use `test-results` when the agent runs a test suite and the reader needs the counts, and needs to find the failing tests quickly.

| Need | Use |
| --- | --- |
| A test run, grouped by file, with failures expanded | `test-results` |
| The raw output of the test command | `terminal` |
| The stack of one error | `stack-trace` |
| A checklist of test work to do | `queue` |

The element does not run tests or parse output. The host converts the results into this shape.

## Quick start

The test results view emits no events. The reader's only actions are opening and closing rows.

### Web

```tsx check
import type { TestResultsData } from "@beyond-digital/aiux-protocol-types/elements";
import { TestResultsView } from "@beyond-digital/aiux-web/elements";

const checkoutRun: TestResultsData = {
  durationMs: 8421,
  suites: [
    {
      name: "src/checkout/cart.test.ts",
      tests: [
        { name: "applies the discount code", status: "passed", durationMs: 42 },
        {
          name: "expires the cart after 30 minutes",
          status: "failed",
          durationMs: 118,
          errorMessage: "expected 'expired' to equal 'active'",
          errorStack: "AssertionError: expected 'expired' to equal 'active'\n    at src/checkout/cart.test.ts:57:5",
        },
      ],
    },
    {
      name: "src/orders/export.test.ts",
      tests: [
        { name: "writes a header row", status: "passed", durationMs: 17 },
        {
          name: "skips rows with a null customer",
          status: "failed",
          durationMs: 64,
          errorMessage: "Received length: 0, expected length: 2",
        },
      ],
    },
  ],
};

export function CheckoutRun({ data = checkoutRun }: { data?: TestResultsData }) {
  return <TestResultsView data={data} />;
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct CheckoutRun: View {
    static let sample = AIETestResultsData(
        suites: [
            AIETestSuiteData(name: "src/checkout/cart.test.ts", tests: [
                AIETestCaseData(name: "applies the discount code", status: .passed, durationMs: 42),
                AIETestCaseData(
                    name: "expires the cart after 30 minutes",
                    status: .failed,
                    durationMs: 118,
                    errorMessage: "expected 'expired' to equal 'active'"
                ),
            ]),
        ],
        durationMs: 8_421
    )

    let data: AIETestResultsData

    var body: some View {
        AIETestResultsView(data: data)
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIETestResultsView
import aiux.elements.model.AIETestCaseData
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIETestStatus
import aiux.elements.model.AIETestSuiteData
import androidx.compose.runtime.Composable

private val sampleRun = AIETestResultsData(
    durationMs = 2_310L,
    suites = listOf(
        AIETestSuiteData(
            name = "src/lib/format-date.test.ts",
            tests = listOf(
                AIETestCaseData(name = "formats UTC dates", status = AIETestStatus.PASSED, durationMs = 4L),
                AIETestCaseData(name = "formats dates in Europe/Paris", status = AIETestStatus.PASSED, durationMs = 6L),
                AIETestCaseData(name = "handles leap days on Windows", status = AIETestStatus.SKIPPED),
            ),
        ),
    ),
)

@Composable
fun FormatRun(data: AIETestResultsData = sampleRun) {
    AIETestResultsView(data = data)
}
```

### Expo

```tsx check
import { AITestResults } from "@beyond-digital/aiux-expo/elements";
import type { TestResultsData } from "@beyond-digital/aiux-expo/elements";

const formatRun: TestResultsData = {
  durationMs: 2310,
  suites: [
    {
      name: "src/lib/format-date.test.ts",
      tests: [
        { name: "formats UTC dates", status: "passed", durationMs: 4 },
        { name: "handles leap days on Windows", status: "skipped" },
      ],
    },
  ],
};

export function FormatRun() {
  return <AITestResults data={formatRun} />;
}
```

## Composing with slot components

Web and Compose expose the summary, the suites and the individual tests. SwiftUI and Expo offer only the data view.

Web:

```tsx check
import type { TestResultsData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  TestResults,
  TestResultsContent,
  TestResultsHeader,
  TestSuite,
} from "@beyond-digital/aiux-web/elements";

export function CheckoutSummary({ data }: { data: TestResultsData }) {
  const failed = data.suites.flatMap((suite) => suite.tests).filter((test) => test.status === "failed");

  return (
    <TestResults>
      <TestResultsHeader
        title={`Ran ${data.suites.flatMap((suite) => suite.tests).length} tests, ${failed.length} failed`}
        status={failed.length > 0 ? "error" : undefined}
        durationMs={data.durationMs}
      />
      <TestResultsContent>
        {data.suites.map((suite) => (
          <TestSuite key={suite.name} suite={suite} />
        ))}
      </TestResultsContent>
    </TestResults>
  );
}
```

Compose builds the same summary from `AIETestResults`, `AIETestSuite` and `AIETestCase`:

```kotlin check
import aiux.elements.elements.AIETestResults
import aiux.elements.elements.AIETestSuite
import aiux.elements.model.AIETestResultsData
import aiux.elements.model.AIETestStatus
import aiux.elements.primitives.AIETraceStatus
import androidx.compose.runtime.Composable

@Composable
fun CheckoutSummary(data: AIETestResultsData) {
    val tests = data.suites.flatMap { it.tests }
    val failed = tests.count { it.status == AIETestStatus.FAILED }

    AIETestResults(
        title = "Ran ${tests.size} tests, $failed failed",
        status = if (failed > 0) AIETraceStatus.Error else AIETraceStatus.Done,
        durationMs = data.durationMs,
    ) {
        data.suites.forEach { suite ->
            AIETestSuite(name = suite.name, tests = suite.tests)
        }
    }
}
```

Compose lets the host place single tests with `AIETestCase`, for example in a custom suite. `AIETestCase` is public for that use.

## Streaming updates

A test run can stream. The host adds each test as it starts, with `status: "running"`, and replaces it when the result arrives. While any test is running, the summary title shows the running state with a shimmer, unless a test has already failed.

```tsx check
import type { TestCaseData, TestResultsData } from "@beyond-digital/aiux-protocol-types/elements";
import { TestResultsView } from "@beyond-digital/aiux-web/elements";

export function applyResult(data: TestResultsData, suiteName: string, result: TestCaseData): TestResultsData {
  return {
    ...data,
    suites: data.suites.map((suite) =>
      suite.name === suiteName
        ? {
            ...suite,
            tests: suite.tests.map((test) => (test.name === result.name ? result : test)),
          }
        : suite,
    ),
  };
}

export function LiveTestRun({ data }: { data: TestResultsData }) {
  return <TestResultsView data={data} />;
}
```

Send the whole `data` each time. The element does not merge results. A suite that is added later appears under the run, and a suite that has a failed test opens by default.

## Open and closed defaults

- The run is closed by default, so the reader sees the counts first.
- Setting `defaultOpen: true` in the data opens the run on first render. Web's `autoOpen` on `TestResults` does the same for the composed form.
- A test file opens by itself when any test in it has failed. Otherwise it stays closed.
- Once the reader opens or closes a run or a file, that choice wins.
- Opening takes 200 ms and closing takes 160 ms, both ease-out, with the height and content opacity animating together. Reduced motion makes changes instant.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| All passing | every test `passed` | "Ran N tests, 0 failed" as a plain row. |
| Some failing | any test `failed` | "Ran N tests, M failed" in the error colour and icon. Each file with a failure opens. |
| Skipped | any test `skipped` | ", K skipped" after the counts. Skipped tests show a dashed circle. |
| Running | any test `running` | The title shimmers. Running tests show a spinner. |
| Failed test with error | `errorMessage` or `errorStack` set | The test shows a destructive block with the message and the stack. |
| Failed test without error | no error text | The test shows the cross only. |
| No suites | `suites: []` | A plain row with "Ran 0 tests, 0 failed". Nothing to expand. |

Durations are shown as "842 ms" below one second, and then in seconds or minutes, such as "48s" or "1m 5s".

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| None | | The test results view emits no events. Use the host's own controls to re-run tests. |

## Behaviour and accessibility

- Every test shows its status by icon and by text, so the state does not depend on colour.
- Error text is shown in full in a code block. It is not read as markdown.
- Touch targets are at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [Test results API](../reference/test-results.md).
