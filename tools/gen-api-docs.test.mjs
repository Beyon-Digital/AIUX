import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';

import { lex, parseNative, publicDecls, renderDecl } from './api-docs/native.mjs';
import { nativeEvents } from './api-docs/native-events.mjs';
import { buildReference, missingFromReference, OUT_DIR, scanPublicNames, staleFiles } from './gen-api-docs.mjs';

const root = resolve(import.meta.dirname, '..');
const render = (source, lang) =>
  publicDecls(parseNative(source, lang).decls).map((d) => renderDecl(d, '', { withDoc: true })).join('\n\n');

test('lex: braces in strings and comments are masked, interpolated code stays', () => {
  const swift = lex('let a = "{ \\(name) }" // {\n/* { /* } */ */ let b = #"}"#', 'swift');
  assert.equal(swift.mask.length, swift.source.length);
  assert.doesNotMatch(swift.mask, /[{}]/);
  assert.match(swift.mask, /name/);
  const kotlin = lex('val a = "${items.map { it }}" + \'{\' + """}"""', 'kotlin');
  assert.equal(kotlin.mask.match(/\{/g).length, kotlin.mask.match(/\}/g).length);
  assert.match(kotlin.mask, /items\.map/);
});

test('swift: public signatures with defaults and docs; bodies and private API dropped', () => {
  const out = render(`
/// A row.
public struct AIERow<Content: View>: View {
    private var hidden: Int
    public private(set) var count = 0
    public var isOpen: Bool { count > 0 }

    /// Makes a row.
    public init(
        title: String = "}",
        onEvent: @escaping (Int) -> Void = { _ in },
        @ViewBuilder content: () -> Content
    ) {
        let local = 1
    }

    public var body: some View { Text("x") }
    func internalOne() {}
}

public enum AIEKind: String { case a, b }

public extension View {
    func aieThing(_ on: Bool = true) -> some View { self }
}

struct Internal { public var x: Int }
`, 'swift');
  assert.match(out, /\/\*\* A row\. \*\/\npublic struct AIERow<Content: View>: View \{/);
  assert.match(out, /public private\(set\) var count = 0/);
  assert.match(out, /public var isOpen: Bool \{ get \}/);
  assert.match(out, /title: String = "\}",\n {8}onEvent: @escaping \(Int\) -> Void = \{ _ in \},/);
  assert.match(out, /case a, b/);
  assert.match(out, /public extension View \{\n {4}func aieThing\(_ on: Bool = true\) -> some View\n\}/);
  assert.doesNotMatch(out, /hidden|local|body|internalOne|Internal/);
});

test('kotlin: default visibility is public; entries, constructors and members are listed', () => {
  const out = render(`
/** A state. */
@Serializable
enum class AIEState {
    @SerialName("a-b") A_B,
    DONE,
}

data class AIEData(
    val id: String,
    val tags: List<String> = emptyList(),
) {
    companion object {
        fun of(id: String) = AIEData(id)
    }
    private val secret = 1
}

@Composable
fun AIEView(
    data: AIEData,
    onEvent: (AIEData) -> Unit = {},
) {
    val local = remember { object : Any() {} }
}

fun aieSize(data: AIEData): Int =
    data.tags
        .size

val AIEData.first: String? get() = tags.firstOrNull()

internal fun hidden() = Unit
private class Secret { fun inside() = Unit }
`, 'kotlin');
  assert.match(out, /@Serializable\nenum class AIEState \{\n {4}@SerialName\("a-b"\) A_B,\n {4}DONE\n\}/);
  assert.match(out, /val tags: List<String> = emptyList\(\),\n\) \{\n {4}companion object \{\n {8}fun of\(id: String\)\n/);
  assert.match(out, /@Composable\nfun AIEView\(\n {4}data: AIEData,\n {4}onEvent: \(AIEData\) -> Unit = \{\},\n\)/);
  assert.match(out, /fun aieSize\(data: AIEData\): Int/);
  assert.match(out, /val AIEData\.first: String\?/);
  assert.doesNotMatch(out, /secret|local|hidden|Secret|inside|\.size/);
});

test('scanPublicNames: finds public declarations only', () => {
  assert.deepEqual(
    scanPublicNames('public struct A {\n  public func b() {}\n  func c() {}\n}\n@MainActor public final class D {}', 'swift'),
    ['A', 'b', 'D'],
  );
  assert.deepEqual(
    scanPublicNames('@Composable fun <T> AIEList() {}\nval AIEData.id2: String\n    fun nested() {}\ninternal fun no() {}\nprivate val nope = 1', 'kotlin'),
    ['AIEList', 'id2'],
  );
});

test('nativeEvents: follows references, but a static helper does not claim its siblings', () => {
  const actions = { 'aiux.a': [], 'aiux.b': [], 'aiux.c': [] };
  const files = [
    ['Message.swift', `public struct AIEMessagePresentation {
      public static func link() -> AIEEvent { AIEEvent("aiux.a") }
      public static func copy() -> AIEEvent { AIEEvent("aiux.b") }
    }`],
    ['Reasoning.swift', `public struct AIEReasoningView {
      // aiux.c in a comment is not an event
      func open() { send(AIEMessagePresentation.link()) }
    }`],
  ].map(([path, source]) => ({ path, parsed: parseNative(source, 'swift') }));
  const events = nativeEvents(files, ['Message.swift', 'Reasoning.swift'], actions);
  assert.deepEqual([...events.get('Message.swift')].sort(), ['aiux.a', 'aiux.b']);
  assert.deepEqual([...events.get('Reasoning.swift')], ['aiux.a']);
});

test('reference: deterministic and complete for the current sources', () => {
  const outputs = buildReference(root);
  assert.deepEqual(buildReference(root), outputs);
  assert.deepEqual(missingFromReference(root, outputs), []);
  assert.equal(Object.keys(outputs).length, 23);

  const tool = outputs[`${OUT_DIR}/tool.md`];
  assert.match(tool, /^<!-- GENERATED by tools\/gen-api-docs\.mjs/);
  assert.match(tool, /\| `approvalId`, `decision`|\| `aiux\.approval\.resolve` \|/);
  for (const heading of ['ToolView', 'AIEToolView', 'AITool']) assert.ok(tool.includes(`### \`${heading}\``), heading);
  // `Response` without sources cannot raise a citation event.
  assert.doesNotMatch(outputs[`${OUT_DIR}/reasoning.md`], /aiux\.citation\.open/);
});

test('missingFromReference: reports a component dropped from its page', () => {
  const outputs = buildReference(root);
  for (const path of Object.keys(outputs)) {
    outputs[path] = outputs[path]
      .replaceAll('### `ToolView`', '### `Gone`')
      .replaceAll('fun AIEToolView(', 'fun Gone(')
      .replaceAll('struct AIEToolView', 'struct Gone');
  }
  const missing = missingFromReference(root, outputs).join('\n');
  assert.match(missing, /typescript: ToolView/);
  assert.match(missing, /kotlin: AIEToolView/);
  assert.match(missing, /swift: AIEToolView/);
});

test('staleFiles: changed, missing and orphaned generated pages', (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'aiux-api-docs-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const write = (path, text) => {
    mkdirSync(dirname(join(dir, path)), { recursive: true });
    writeFileSync(join(dir, path), text);
  };
  const marker = '<!-- GENERATED by tools/gen-api-docs.mjs from source. Do not edit. -->';
  write(`${OUT_DIR}/same.md`, 'same');
  write(`${OUT_DIR}/changed.md`, 'old');
  write(`${OUT_DIR}/removed.md`, `${marker}\n`);
  write(`${OUT_DIR}/handwritten.md`, 'mine');
  const outputs = {
    [`${OUT_DIR}/same.md`]: 'same',
    [`${OUT_DIR}/changed.md`]: 'new',
    [`${OUT_DIR}/missing.md`]: 'new',
  };
  assert.deepEqual(staleFiles(dir, outputs), {
    stale: ['changed', 'missing', 'removed'].map((n) => `${OUT_DIR}/${n}.md`),
    orphans: [`${OUT_DIR}/removed.md`],
  });
});

// A repeated `??.` must not make the declaration patterns backtrack exponentially.
test('declaration patterns stay linear on repeated optional receivers', () => {
  const hostile = `fun\t${'??.'.repeat(28)}!`;
  for (const run of [() => scanPublicNames(hostile, 'kotlin'), () => parseNative(hostile, 'kotlin')]) {
    const started = performance.now();
    run();
    assert.ok(performance.now() - started < 500, `took ${Math.round(performance.now() - started)} ms`);
  }
});

test('extension receivers with nullable and nested generic types still resolve', () => {
  const source = [
    'fun String?.shout(): String = this ?: ""',
    'fun <T> Map<String, List<T>>.firstOf(key: String): T? = null',
    'val a.b.Outer<Inner<Int>>?.size2: Int get() = 0',
  ].join('\n');
  assert.deepEqual(scanPublicNames(source, 'kotlin'), ['shout', 'firstOf', 'size2']);
});
