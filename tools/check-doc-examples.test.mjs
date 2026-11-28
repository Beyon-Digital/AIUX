import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';

import {
  checkExamples,
  extractExamples,
  kotlinSource,
  mapKotlinErrors,
  mapSwiftErrors,
  mapTypeScriptErrors,
  parseArgs,
  swiftSource,
} from './check-doc-examples.mjs';

const doc = (...lines) => lines.join('\n');
const example = (line, ...code) => ({ file: 'docs/elements/a.md', line, code });

test('extractExamples: tagged blocks only, with the line of the first code line', () => {
  const { examples, problems } = extractExamples(doc(
    '# A',
    '```tsx check',
    'const a = 1;',
    '```',
    '```tsx',
    'not compiled',
    '```',
    '````md',
    '```swift check',
    'nested, so text',
    '```',
    '````',
    '- item',
    '  ~~~kotlin check',
    '  fun a() {',
    '      Unit',
    '  }',
    '  ~~~',
  ), 'a.md');
  assert.deepEqual(problems, []);
  assert.deepEqual(examples.map((e) => [e.lang, e.line, e.code]), [
    ['ts', 3, ['const a = 1;']],
    ['kotlin', 15, ['fun a() {', '    Unit', '}']],
  ]);
});

test('extractExamples: an unsupported tag or an unclosed block is a problem', () => {
  const { examples, problems } = extractExamples(doc('```ts check', 'x', '```', '```swift check', 'y'), 'a.md');
  assert.deepEqual(examples, []);
  assert.equal(problems.length, 2);
  assert.match(problems[0], /^a\.md:1: `ts check`/);
  assert.match(problems[1], /^a\.md:4: unclosed/);
});

test('TypeScript errors point at the markdown line', () => {
  const output = doc('example-2.tsx(2,5): error TS2322: Bad.', '  Detail.', '../x.ts(1,1): error TS1: Library.');
  assert.deepEqual(mapTypeScriptErrors(output, [example(3, 'a'), example(20, 'a', 'b')]), [
    'docs/elements/a.md:21:5: error TS2322: Bad.\n  Detail.',
    '../x.ts(1,1): error TS1: Library.',
  ]);
});

test('Swift source namespaces blocks, hoists imports and keeps lines', () => {
  const examples = [
    example(10, 'import SwiftUI', 'struct A {}'),
    example(30, 'import SwiftUI', 'import AIUXElements', 'func b() {', '  bad', '}'),
  ];
  const { text, spans } = swiftSource(examples);
  const lines = text.split('\n');
  assert.equal(lines.filter((l) => l === 'import SwiftUI').length, 1);
  assert.ok(lines.indexOf('import AIUXElements') < lines.indexOf('enum DocExample1 {'));
  assert.ok(lines.includes('enum DocExample2 {'));
  const row = lines.indexOf('  bad') + 1;
  const output = `/x/ZZDocExamplesGenerated.swift:${row}:3: \u001b[1;31merror: \u001b[0mnope`;
  assert.deepEqual(mapSwiftErrors(output, spans), ['docs/elements/a.md:33:3: error: nope']);
  assert.match(mapSwiftErrors('linker exploded', spans)[0], /swift build failed:\nlinker exploded/);
});

test('Kotlin source gets its own package, and errors map back', () => {
  const block = example(7, '@file:OptIn(X::class)', 'package mine', 'import a.B', 'val x = bad');
  const { text, offset } = kotlinSource(block, 4);
  assert.deepEqual(text.split('\n').slice(0, offset), ['@file:OptIn(X::class)', 'package aiuxdocexamples.example4']);
  assert.doesNotMatch(text, /package mine/);
  const files = new Map([['DocExample4.kt', { example: block, offset }]]);
  const row = text.split('\n').indexOf('val x = bad') + 1;
  assert.deepEqual(mapKotlinErrors(`e: file:///x/DocExample4.kt:${row}:9 Unresolved reference 'bad'.`, files), [
    "docs/elements/a.md:10:9: error: Unresolved reference 'bad'.",
  ]);
  assert.deepEqual(mapKotlinErrors(`e: /x/DocExample4.kt: (${row}, 9): No`, files), ['docs/elements/a.md:10:9: error: No']);
});

function fixtureRoot(t) {
  const root = mkdtempSync(join(tmpdir(), 'aiux-doc-examples-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  for (const dir of ['renderers/swiftui/Tests/AIUXElementsTests', 'renderers/compose-elements/src/test/kotlin']) {
    mkdirSync(join(root, dir), { recursive: true });
  }
  const path = join(root, 'docs/elements/guides/a.md');
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, doc('```swift check', 'struct A {}', '```', '```kotlin check', 'fun a() = Unit', '```'));
  return root;
}
const swiftFile = 'renderers/swiftui/Tests/AIUXElementsTests/ZZDocExamplesGenerated.swift';
const kotlinDir = 'renderers/compose-elements/src/test/kotlin/aiuxdocexamples';

test('temporary files exist during a build and are removed after failure or a thrown error', (t) => {
  const root = fixtureRoot(t);
  const seen = [];
  const run = (command) => {
    if (command === 'swift') seen.push(readFileSync(join(root, swiftFile), 'utf8').includes('struct A {}'));
    else seen.push(readdirSync(join(root, kotlinDir)).join() === 'DocExample1.kt');
    return { status: 1, output: 'boom' };
  };
  const { errors, counts } = checkExamples(root, { run, log: () => {} });
  assert.deepEqual(seen, [true, true]);
  assert.deepEqual(counts, { ts: 0, swift: 1, kotlin: 1 });
  assert.equal(errors.length, 2);
  assert.equal(existsSync(join(root, swiftFile)), false);
  assert.equal(existsSync(join(root, kotlinDir)), false);

  const explode = () => {
    throw new Error('crash');
  };
  for (const only of ['swift', 'kotlin']) {
    assert.throws(() => checkExamples(root, { only, run: explode, log: () => {} }), /crash/);
  }
  assert.equal(existsSync(join(root, swiftFile)), false);
  assert.equal(existsSync(join(root, kotlinDir)), false);
});

test('filters limit files, and a filter that matches nothing fails', (t) => {
  const root = fixtureRoot(t);
  const run = () => assert.fail('nothing to build');
  assert.match(checkExamples(root, { filters: ['nope'], run, log: () => {} }).errors[0], /No markdown file/);
  assert.deepEqual(checkExamples(root, { only: 'ts', filters: ['guides'], run, log: () => {} }).errors, []);
});

test('parseArgs', () => {
  assert.deepEqual(parseArgs(['--only=swift', 'web.md']), { only: 'swift', filters: ['web.md'] });
  assert.throws(() => parseArgs(['--only=java']), /--only/);
  assert.throws(() => parseArgs(['--fast']), /Unknown option/);
});
