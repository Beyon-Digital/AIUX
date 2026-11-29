// Every element in design/elements.json must reach all three platforms.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";

const path = (relative: string) =>
  fileURLToPath(new URL(relative, import.meta.url));
const read = (relative: string) => readFileSync(path(relative), "utf8");

const { elements } = JSON.parse(read("../../../design/elements.json")) as {
  elements: { id: string; name: string; data: string }[];
};
const swift = read("../ios/Sources/AIUXElementContent.swift");
const kotlin = read(
  "../android/src/main/java/aiux/expo/AIUXElementContent.kt",
);

describe("element catalogue", () => {
  it("has up-to-date generated wrappers", () => {
    expect(() =>
      execFileSync(process.execPath, [
        path("../../../tools/gen-expo-elements.mjs"),
        "--check",
      ]),
    ).not.toThrow();
  });

  it.each(elements)("routes $id on iOS and Android", ({ id, name, data }) => {
    expect(swift).toContain(`case "${id}":`);
    expect(swift).toContain(`AIE${data}.self`);
    expect(swift).toContain(`AIE${name}View(data: $0`);
    expect(kotlin).toContain(`"${id}" -> `);
    expect(kotlin).toContain(`AIE${data}.serializer()`);
    expect(kotlin).toContain(`AIE${name}View(it, `);
  });
});
