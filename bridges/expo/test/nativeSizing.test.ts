// The native element views have no test target here, so these guard the sources
// against two layout defects. Behaviour is verified on devices.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";

const read = (relative: string) =>
  readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");

const kotlin = read("../android/src/main/java/aiux/expo/AIUXElementView.kt");
const swift = read("../ios/Sources/AIUXElementView.swift");

describe("Android element view", () => {
  // React Native lays out clipped (detached) rows; the view skips its children
  // then, so it has to lay out again once attached or the row stays blank.
  it("requests a layout when it is attached", () => {
    expect(kotlin).toMatch(
      /override fun onAttachedToWindow\(\) \{\s*super\.onAttachedToWindow\(\)\s*requestLayout\(\)\s*\}/,
    );
  });
});

describe("iOS element view", () => {
  // `setStyleSize` mounts synchronously, once per element of a mounting list.
  it("sends content sizes as events only, each size once", () => {
    expect(swift).not.toMatch(/\bsetStyleSize\(/);
    expect(swift).not.toMatch(/\bsetViewSize\(/);
    expect(swift).toContain("reportedSize.report(measured)");
    expect(swift).toContain("onContentSize([");
  });
});
