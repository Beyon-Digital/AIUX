// Compiles the code blocks tagged `tsx check`, `swift check` or `kotlin check`
// in docs/elements/**/*.md. See docs/elements/CONTRIBUTING-docs.md.
// Usage: node tools/check-doc-examples.mjs [--only=ts|swift|kotlin] [path filter…]
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { basename, dirname, join, posix, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const repoRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const DOCS = 'docs/elements';
const LANGUAGES = { tsx: 'ts', swift: 'swift', kotlin: 'kotlin' };

const SWIFT_PACKAGE = 'renderers/swiftui';
const SWIFT_FILE = `${SWIFT_PACKAGE}/Tests/AIUXElementsTests/ZZDocExamplesGenerated.swift`;
const KOTLIN_DIR = 'renderers/compose-elements/src/test/kotlin/aiuxdocexamples';
const KOTLIN_TASK = ':renderers:compose-elements:compileDebugUnitTestKotlin';
/** The temporary TypeScript project sits here, so `react-native` resolves. */
const TS_HOME = 'bridges/expo';
const TS_PREFIX = '.doc-examples-';

// Extraction.

/**
 * Fenced blocks tagged `check`. `line` is the 1-based line of the first line of
 * code. Fences nested in a longer fence are text, so they are not extracted.
 */
export function extractExamples(markdown, file) {
  const lines = markdown.split(/\r?\n/);
  const examples = [];
  const problems = [];
  for (let i = 0; i < lines.length; i++) {
    const open = /^([ \t]*)(`{3,}|~{3,})(.*)$/.exec(lines[i]);
    if (!open || (open[2][0] === '`' && open[3].includes('`'))) continue;
    const [, indent, ticks, info] = open;
    const close = new RegExp(`^[ \\t]*${ticks[0]}{${ticks.length},}[ \\t]*$`);
    let end = i + 1;
    while (end < lines.length && !close.test(lines[end])) end++;
    const [language = '', ...flags] = info.trim().split(/\s+/);
    if (flags.includes('check')) {
      const where = `${file}:${i + 1}`;
      if (!Object.hasOwn(LANGUAGES, language)) {
        problems.push(`${where}: \`${language} check\` is not compiled; use tsx, swift or kotlin`);
      } else if (end === lines.length) {
        problems.push(`${where}: unclosed code fence`);
      } else {
        const strip = new RegExp(`^[ \\t]{0,${indent.length}}`);
        examples.push({
          file,
          line: i + 2,
          lang: LANGUAGES[language],
          code: lines.slice(i + 1, end).map((l) => l.replace(strip, '')),
        });
      }
    }
    i = end;
  }
  return { examples, problems };
}

function markdownFiles(root, directory = DOCS) {
  if (!existsSync(resolve(root, directory))) return [];
  return readdirSync(resolve(root, directory), { withFileTypes: true })
    .flatMap((entry) => {
      const path = posix.join(directory, entry.name);
      if (entry.isDirectory()) return markdownFiles(root, path);
      return entry.name.endsWith('.md') ? [path] : [];
    })
    .sort();
}

/** The markdown position of `line` (1-based) in an example's code. */
const at = (example, line, column) =>
  `${example.file}:${example.line + Math.min(Math.max(line, 1), example.code.length || 1) - 1}${column ? `:${column}` : ''}`;

// TypeScript.

/** Every workspace package export, pointed at its source so nothing needs building. */
export function workspacePaths(root) {
  const paths = {};
  const packages = ['adapters/shared', 'bindings/wasm/js', 'bridges/expo', 'renderers/web', 'transports/javascript'];
  for (const directory of packages) {
    const manifest = resolve(root, directory, 'package.json');
    if (!existsSync(manifest)) continue;
    const { name, exports, types } = JSON.parse(readFileSync(manifest, 'utf8'));
    const entries = exports && typeof exports === 'object' ? Object.entries(exports) : [['.', { types }]];
    for (const [key, value] of entries) {
      const declared = typeof value === 'string' ? value : value?.types;
      const stem = /^(?:\.\/)?dist\/(.*)\.d\.ts$/.exec(declared ?? '')?.[1];
      if (stem === undefined) continue;
      const source = ['.ts', '.tsx'].map((x) => resolve(root, directory, 'src', stem + x)).find(existsSync);
      if (source) paths[posix.join(name, key)] = [source];
    }
  }
  return paths;
}

function checkTypeScript(root, examples, run) {
  const home = resolve(root, TS_HOME);
  for (const name of readdirSync(home)) {
    if (name.startsWith(TS_PREFIX)) rmSync(join(home, name), { recursive: true, force: true });
  }
  const work = mkdtempSync(join(home, TS_PREFIX));
  try {
    const files = examples.map((example, i) => {
      const name = `example-${i + 1}.tsx`;
      // `export {}` keeps each block in its own module scope.
      writeFileSync(join(work, name), `${example.code.join('\n')}\nexport {};\n`);
      return name;
    });
    const paths = workspacePaths(root);
    // Web-only dependencies that examples may import directly.
    paths['lucide-react'] = [resolve(root, 'renderers/web/node_modules/lucide-react')];
    const declarations = resolve(root, 'bridges/expo/src/wasm.d.ts');
    writeFileSync(join(work, 'tsconfig.json'), JSON.stringify({
      compilerOptions: {
        target: 'ES2022',
        lib: ['ES2022', 'DOM', 'DOM.Iterable'],
        module: 'ESNext',
        moduleResolution: 'bundler',
        jsx: 'react-jsx',
        strict: true,
        noEmit: true,
        skipLibCheck: true,
        types: [],
        paths,
      },
      files: [...files, ...(existsSync(declarations) ? [declarations] : [])],
    }, null, 2));
    const tsc = createRequire(resolve(root, 'renderers/web/package.json')).resolve('typescript/bin/tsc');
    const result = run(process.execPath, [tsc, '-p', join(work, 'tsconfig.json'), '--pretty', 'false'], { cwd: work });
    if (result.status === 0) return [];
    return mapTypeScriptErrors(result.output, examples);
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
}

export function mapTypeScriptErrors(output, examples) {
  const errors = [];
  let current = null;
  for (const line of output.split(/\r?\n/)) {
    const match = /^(.*?)\((\d+),(\d+)\): (error .*)$/.exec(line);
    if (match) {
      const example = examples[Number(/^example-(\d+)\.tsx$/.exec(basename(match[1]))?.[1]) - 1];
      current = errors.push(example ? `${at(example, Number(match[2]), match[3])}: ${match[4]}` : line) - 1;
    } else if (/^\s+\S/.test(line) && current !== null) errors[current] += `\n${line}`;
    else if (line.startsWith('error ')) current = errors.push(line) - 1;
  }
  return errors.length ? errors : [`TypeScript failed:\n${tail(output)}`];
}

// Swift.

const SWIFT_IMPORT = /^\s*(?:@\w+(?:\([^)]*\))?\s+)*import\s+(?:(?:typealias|struct|class|enum|protocol|let|var|func)\s+)?[\w.]+\s*(?:\/\/.*)?$/;

/** One file: hoisted imports, then each block inside its own `enum DocExampleN`. */
export function swiftSource(examples) {
  const imports = new Set();
  for (const example of examples) {
    for (const line of example.code) if (SWIFT_IMPORT.test(line)) imports.add(line.trim());
  }
  const lines = ['// Temporary file written by tools/check-doc-examples.mjs.', ...[...imports].sort(), ''];
  const spans = examples.map((example, i) => {
    lines.push(`enum DocExample${i + 1} {`);
    const first = lines.length + 1;
    // A blank line stands in for each import, so line numbers still match.
    lines.push(...example.code.map((l) => (SWIFT_IMPORT.test(l) ? '' : l)));
    lines.push('}', '');
    // The closing brace belongs to the block: unbalanced code fails there.
    return { example, first, last: lines.length };
  });
  return { text: lines.join('\n'), spans };
}

export function mapSwiftErrors(output, spans) {
  const errors = new Set();
  let unmapped = false;
  for (const line of stripColour(output).split(/\r?\n/)) {
    const match = /^(.*?\.swift):(\d+):(\d+): error: (.*)$/.exec(line);
    if (!match) continue;
    const row = Number(match[2]);
    const span = basename(match[1]) === basename(SWIFT_FILE) && spans.find((s) => row >= s.first - 1 && row <= s.last);
    if (span) errors.add(`${at(span.example, row - span.first + 1, match[3])}: error: ${match[4]}`);
    else {
      unmapped = true;
      errors.add(line);
    }
  }
  if (!errors.size || unmapped) errors.add(`swift build failed:\n${tail(output)}`);
  return [...errors];
}

function checkSwift(root, examples, run) {
  const file = resolve(root, SWIFT_FILE);
  const { text, spans } = swiftSource(examples);
  try {
    writeFileSync(file, text);
    const result = run('swift', ['build', '--build-tests', '--package-path', resolve(root, SWIFT_PACKAGE)], { cwd: root });
    return result.status === 0 ? [] : mapSwiftErrors(result.output, spans);
  } finally {
    rmSync(file, { force: true });
  }
}

// Kotlin.

/** A file per block in its own package; `offset` is the number of added lines. */
export function kotlinSource(example, number) {
  const annotations = example.code.filter((l) => /^\s*@file:/.test(l));
  const header = [...annotations, `package aiuxdocexamples.example${number}`];
  const body = example.code.map((l) => (/^\s*(@file:|package\s)/.test(l) ? '' : l));
  return { text: `${[...header, ...body].join('\n')}\n`, offset: header.length };
}

export function mapKotlinErrors(output, files) {
  const errors = new Set();
  let unmapped = false;
  for (const line of output.split(/\r?\n/)) {
    const match = /^e: (?:file:\/\/)?(.*?\.kt):(?: \()?(\d+)(?::|, )(\d+)\)?:? (.*)$/.exec(line);
    if (match) {
      const found = files.get(basename(match[1]));
      if (found) errors.add(`${at(found.example, Number(match[2]) - found.offset, match[3])}: error: ${match[4]}`);
      else {
        unmapped = true;
        errors.add(line);
      }
    }
  }
  if (!errors.size || unmapped) errors.add(`Gradle failed:\n${tail(output)}`);
  return [...errors];
}

function checkKotlin(root, examples, run) {
  const directory = resolve(root, KOTLIN_DIR);
  rmSync(directory, { recursive: true, force: true });
  try {
    mkdirSync(directory, { recursive: true });
    const files = new Map(examples.map((example, i) => {
      const name = `DocExample${i + 1}.kt`;
      const source = kotlinSource(example, i + 1);
      writeFileSync(join(directory, name), source.text);
      return [name, { example, offset: source.offset }];
    }));
    const wrapper = resolve(root, process.platform === 'win32' ? 'gradlew.bat' : 'gradlew');
    const result = run(wrapper, [KOTLIN_TASK, '--console=plain'], { cwd: root });
    return result.status === 0 ? [] : mapKotlinErrors(result.output, files);
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
}

// Run.

/** The end of a build log, with compiler command lines cut short. */
const tail = (output) =>
  stripColour(output)
    .trimEnd()
    .split('\n')
    .slice(-40)
    .map((l) => (l.length > 400 ? `${l.slice(0, 400)}…` : l))
    .join('\n');
const stripColour = (text) => text.replace(/\u001b\[[0-9;]*m/g, '');

function spawn(command, args, options) {
  const result = spawnSync(command, args, { ...options, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  const output = `${result.stdout ?? ''}${result.stderr ?? ''}`;
  if (result.error) return { status: 1, output: `${output}\n${command}: ${result.error.message}` };
  return { status: result.status ?? 1, output };
}

const CHECKS = { ts: checkTypeScript, swift: checkSwift, kotlin: checkKotlin };

export function checkExamples(root, { only, filters = [], run = spawn, log = console.log } = {}) {
  const files = markdownFiles(root).filter((f) => !filters.length || filters.some((x) => f.includes(x)));
  const errors = [];
  if (filters.length && !files.length) errors.push(`No markdown file under ${DOCS} matches ${filters.join(', ')}`);
  const examples = [];
  for (const file of files) {
    const found = extractExamples(readFileSync(resolve(root, file), 'utf8'), file);
    examples.push(...found.examples);
    errors.push(...found.problems);
  }
  const counts = {};
  for (const [lang, check] of Object.entries(CHECKS)) {
    if (only && only !== lang) continue;
    const selected = examples.filter((e) => e.lang === lang);
    counts[lang] = selected.length;
    log(`${lang}: ${selected.length} example(s)`);
    if (selected.length) errors.push(...check(root, selected, run));
  }
  return { errors, counts };
}

export function parseArgs(argv, root = repoRoot) {
  let only;
  const filters = [];
  for (const arg of argv) {
    if (arg.startsWith('--only=')) {
      only = arg.slice('--only='.length);
      if (!Object.hasOwn(CHECKS, only)) throw new Error(`--only takes ts, swift or kotlin, not ${only}`);
    } else if (arg.startsWith('-')) throw new Error(`Unknown option ${arg}`);
    // An existing path may be given any way; match it as the repository sees it.
    else filters.push(existsSync(resolve(arg)) ? relative(root, resolve(arg)).split(sep).join('/') : arg);
  }
  return { only, filters };
}

export function main(argv = process.argv.slice(2)) {
  let options;
  try {
    options = parseArgs(argv);
  } catch (error) {
    console.error(`${error.message}\nUsage: node tools/check-doc-examples.mjs [--only=ts|swift|kotlin] [path filter…]`);
    return 2;
  }
  // Handling the signals lets the running compiler stop and the cleanup run.
  let interrupted = false;
  const interrupt = () => {
    interrupted = true;
  };
  for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, interrupt);
  const { errors } = checkExamples(repoRoot, options);
  if (errors.length) {
    console.error(`\n${errors.join('\n')}\n\nDocumentation examples failed to compile.`);
    return 1;
  }
  if (interrupted) return 130;
  console.log('Documentation examples compile.');
  return 0;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) process.exitCode = main();
