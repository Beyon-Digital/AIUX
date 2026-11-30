// The dynamic iOS framework imports `fstat`, a required-reason API.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";

const read = (relative: string) =>
  readFileSync(
    fileURLToPath(new URL(`../../../bindings/swift/${relative}`, import.meta.url)),
    "utf8",
  );

describe("AIUXCoreFFI privacy manifest", () => {
  it("declares the file timestamp category with its reason", () => {
    expect(read("PrivacyInfo.xcprivacy")).toMatch(
      /<string>NSPrivacyAccessedAPICategoryFileTimestamp<\/string>\s*<key>NSPrivacyAccessedAPITypeReasons<\/key>\s*<array>\s*<string>C617\.1<\/string>/,
    );
  });

  it("is copied into every framework, and a device dSYM is written", () => {
    const script = read("package-xcframework-dynamic.sh");
    expect(script).toContain(
      'cp "$HERE/PrivacyInfo.xcprivacy" "$framework/PrivacyInfo.xcprivacy"',
    );
    expect(script).toContain('-o "$OUT/$NAME.dSYMs/$NAME.framework.dSYM"');
    expect(script).toContain('check_required_reasons "$framework/$NAME"');
  });
});
