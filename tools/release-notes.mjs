#!/usr/bin/env node
// Release-notes generator — Phase 8 (plan §16).
//
// Builds a conventional-commit changelog between two refs:
//   node tools/release-notes.mjs [base-ref] [head-ref]
// (defaults: previous reachable tag → HEAD; falls back to full history when
// no earlier tag exists — e.g. the first release).
//
// Grouping: feat/fix/perf/docs/test/refactor/build/ci/chore + breaking.
// Non-conventional subjects land in "Other". Output is Markdown to stdout —
// release.yml pipes it into `gh release create --notes-file`.

import { execSync } from "node:child_process";

const [, , baseArg, headArg] = process.argv;
const head = headArg ?? "HEAD";

function sh(cmd) {
  return execSync(cmd, { encoding: "utf8" }).trim();
}

function defaultBase() {
  try {
    // newest tag reachable from head, excluding head's own tag
    return sh(`git describe --tags --abbrev=0 ${head}^ 2>/dev/null`);
  } catch {
    return "";
  }
}

// An empty base arg (release.yml passes "") means auto-detect the previous
// tag — a literal "" is never a usable ref.
const base = baseArg || defaultBase();
const range = base ? `${base}..${head}` : head;

const lines = sh(`git log ${range} --pretty=format:%s%x1f%h%x1f%an`)
  .split("\n")
  .filter(Boolean)
  .filter((l) => !/^Merge /.test(l))
  .map((l) => {
    const [subject, sha, author] = l.split("\x1f");
    return { subject, sha, author };
  });

const GROUPS = [
  ["breaking", /^(?:\w+(?:\([^)]*\))?!|BREAKING)/, "Breaking changes"],
  ["feat", /^feat(?:\([^)]*\))?!?:/, "Features"],
  ["fix", /^fix(?:\([^)]*\))?!?:/, "Fixes"],
  ["perf", /^perf(?:\([^)]*\))?:/, "Performance"],
  ["refactor", /^refactor(?:\([^)]*\))?:/, "Refactoring"],
  ["docs", /^docs(?:\([^)]*\))?:/, "Documentation"],
  ["test", /^test(?:\([^)]*\))?:/, "Tests"],
  ["build", /^build(?:\([^)]*\))?:/, "Build"],
  ["ci", /^ci(?:\([^)]*\))?:/, "CI"],
  ["chore", /^chore(?:\([^)]*\))?:/, "Chores"],
];

const buckets = new Map(GROUPS.map(([k]) => [k, []]));
const other = [];

for (const { subject, sha, author } of lines) {
  const clean = subject.replace(/^\w+(?:\([^)]*\))?!?:\s*/, "");
  const entry = `- ${clean} ([${sha}]) — ${author}`;
  const group = GROUPS.find(([, re]) => re.test(subject));
  if (group) buckets.get(group[0]).push(entry);
  else other.push(`- ${subject} ([${sha}]) — ${author}`);
}

const tagName = head === "HEAD" ? sh("git describe --tags --exact-match HEAD 2>/dev/null || echo upcoming") : head;

console.log(`## AIUX ${tagName}`);
console.log("");
if (tagName === "v0.1.1") {
  console.log("First installable release: eight public npm packages under `@beyond-digital` on `latest`, plus Swift/Android distribution bundles. Rust and Flutter use Git dependencies; crates.io, pub.dev, Maven Central and CocoaPods registry publication are not configured. Plain React Native Fabric and GraphQL remain private scaffolds.");
  console.log("");
  console.log("The owner approved a regular release on 2026-10-03 and reports accessibility testing on iOS and Android simulators. Individual checklist items, physical devices, Flutter accessibility and specific screen-reader results remain unverified. CI validates package contents, clean JS/WASM installs and native consumer compilation; compilation does not establish manual accessibility coverage.");
  console.log("");
  console.log("Install: `npm install @beyond-digital/aiux-web@0.1.1 @beyond-digital/aiux-core@0.1.1` or `npx expo install @beyond-digital/aiux-expo@0.1.1`. See [all consumer commands](https://github.com/Beyon-Digital/AIUX/blob/v0.1.1/docs/integration/install.md).");
  console.log("");
} else if (tagName === "v0.3.0") {
  console.log("Adds the AI Elements libraries (21 elements) for web, SwiftUI, Compose and Expo, and protocol 0.2. Published to npm `latest`. SwiftUI and Android ship as bundles attached to this release; Rust and Flutter use Git dependencies.");
  console.log("");
  console.log(`**Breaking changes** ([migration guide](https://github.com/Beyon-Digital/AIUX/blob/v0.3.0/docs/elements/migration-0.3.md)): iOS 18 and macOS 15 minimum; React 19; unified action ids and payloads; changed web DOM and CSS classes. The core accepts protocol 0.1 and 0.2; earlier cores reject 0.2.`);
  console.log("");
  console.log("The owner approved a stable release on 2026-11-29. Physical devices, iPad, an iOS 18 runtime, VoiceOver and TalkBack were not checked for the element libraries. CI validates package contents, clean JS/WASM installs and native consumer compilation; compilation does not establish manual accessibility coverage.");
  console.log("");
  console.log("Install: `npm install @beyond-digital/aiux-web@0.3.0 @beyond-digital/aiux-core@0.3.0` or `npx expo install @beyond-digital/aiux-expo@0.3.0`. See [all consumer commands](https://github.com/Beyon-Digital/AIUX/blob/v0.3.0/docs/integration/install.md).");
  console.log("");
} else if (tagName === "v0.3.1") {
  console.log("Fixes for 0.3.0: blank Android rows in clipped lists, an Android memory leak in Expo views that could crash long lists, slow iOS list mounting, remounted row heights, Android image thumbnails, web design tokens overwriting host CSS variables, composer defects, and an iOS privacy manifest and dSYM. The iOS Expo package now links with React Native built from source, and Expo SDK 58 is accepted.");
  console.log("");
  console.log(`**Check before upgrading** ([changes in 0.3.1](https://github.com/Beyon-Digital/AIUX/blob/v0.3.1/docs/elements/migration-0.3.md#changes-in-031)): web design tokens moved off \`:root\`; on iOS Expo element heights are applied through the component style; Android now fetches web image attachments.`);
  console.log("");
  console.log("Physical devices and screen readers were not checked. CI validates package contents, clean JS/WASM installs and native consumer compilation; compilation does not establish manual accessibility coverage.");
  console.log("");
  console.log("Install: `npm install @beyond-digital/aiux-web@0.3.1 @beyond-digital/aiux-core@0.3.1` or `npx expo install @beyond-digital/aiux-expo@0.3.1`. See [all consumer commands](https://github.com/Beyon-Digital/AIUX/blob/v0.3.1/docs/integration/install.md).");
  console.log("");
} else if (tagName === "v0.3.2") {
  console.log("Adds `image.size`, `list.plain` and `listItem.avatar` to the surface schema (core, SwiftUI and web; Compose and Flutter read `list.plain`), draws an `actions` node that sets `alignment` as one compact row, lets hosts set the composer and fonts, and brings message actions and glass surface styling to the conversation views.");
  console.log("");
  console.log(`**Check before upgrading** ([changes in 0.3.2](https://github.com/Beyon-Digital/AIUX/blob/v0.3.2/docs/elements/migration-0.3.md#changes-in-032)): the 0.3.1 core rejects the new surface fields and drops the whole surface, so send them only to a 0.3.2 core.`);
  console.log("");
  console.log("Physical devices and screen readers were not checked. CI validates package contents, clean JS/WASM installs and native consumer compilation; compilation does not establish manual accessibility coverage.");
  console.log("");
  console.log("Install: `npm install @beyond-digital/aiux-web@0.3.2 @beyond-digital/aiux-core@0.3.2` or `npx expo install @beyond-digital/aiux-expo@0.3.2`. See [all consumer commands](https://github.com/Beyon-Digital/AIUX/blob/v0.3.2/docs/integration/install.md).");
  console.log("");
} else if (tagName.includes("-")) {
  const v = tagName.slice(1);
  console.log(`Release candidate ${v}: published to the npm \`next\` dist-tag and marked as a GitHub prerelease. This is not a stable release — npm \`latest\` continues to resolve the most recent stable version. Every versioned manifest on this tag carries ${v}; verify integrity via \`release-manifest.json\` and \`SHA256SUMS\`.`);
  console.log("");
  console.log(`Install: \`npm install @beyond-digital/aiux-web@next @beyond-digital/aiux-core@next\` (or pin \`@${v}\`) and \`npx expo install @beyond-digital/aiux-expo@next\`. See [all consumer commands](https://github.com/Beyon-Digital/AIUX/blob/${tagName}/docs/integration/install.md).`);
  console.log("");
}
if (base) console.log(`Changes since ${base} (${lines.length} commits).`);
else console.log(`First release — full history (${lines.length} commits).`);
console.log("");

for (const [key, , title] of GROUPS) {
  const items = buckets.get(key);
  if (!items.length) continue;
  console.log(`### ${title}`);
  console.log("");
  items.forEach((i) => console.log(i));
  console.log("");
}
if (other.length) {
  console.log("### Other");
  console.log("");
  other.forEach((i) => console.log(i));
  console.log("");
}
console.log(
  "All release artifacts derive from the tag commit; checksums in `SHA256SUMS`.",
);
