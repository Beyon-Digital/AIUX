// A small declaration reader for Swift and Kotlin sources, enough to list the
// public API with signatures and doc comments. It is not a compiler: it masks
// comments and string literals, then walks declarations scope by scope and
// never looks inside function bodies.

/**
 * Blanks comments and string text (keeping newlines, quotes and interpolated
 * code), so brace matching and keyword scans cannot be fooled.
 */
export function lex(source, lang) {
  const mask = source.split('');
  const comments = [];
  const strings = [];
  const blank = (from, to) => {
    for (let k = from; k < to; k++) if (mask[k] !== '\n') mask[k] = ' ';
  };
  const n = source.length;

  /** Scans code; with `closer`, stops at the unmatched closing character. */
  function code(i, closer) {
    let depth = 0;
    const opener = closer === ')' ? '(' : '{';
    while (i < n) {
      const c = source[i];
      if (source.startsWith('//', i)) {
        let end = source.indexOf('\n', i);
        if (end < 0) end = n;
        comments.push({ start: i, end, text: source.slice(i, end) });
        blank(i, end);
        i = end;
        continue;
      }
      if (source.startsWith('/*', i)) {
        let level = 1;
        let k = i + 2;
        while (k < n && level) {
          if (source.startsWith('/*', k)) { level++; k += 2; } else if (source.startsWith('*/', k)) { level--; k += 2; } else k++;
        }
        comments.push({ start: i, end: k, text: source.slice(i, k) });
        blank(i, k);
        i = k;
        continue;
      }
      if (lang === 'swift' && c === '#') {
        const raw = /^#+(?=")/.exec(source.slice(i, i + 8));
        if (raw) { i = string(i + raw[0].length, raw[0]); continue; }
      }
      if (c === '"') { i = string(i, ''); continue; }
      if (lang === 'kotlin' && c === "'") {
        const char = /^'(\\u[0-9a-fA-F]{4}|\\.|[^\\'\n])'/.exec(source.slice(i, i + 10));
        if (char) { blank(i + 1, i + char[0].length - 1); i += char[0].length; continue; }
      }
      if (closer) {
        if (c === opener) depth++;
        else if (c === closer) {
          if (depth === 0) return i;
          depth--;
        }
      }
      i++;
    }
    return n;
  }

  /** `i` is at the opening quote; `hashes` is the Swift raw-string prefix. */
  function string(i, hashes) {
    const triple = source.startsWith('"""', i);
    const quote = triple ? '"""' : '"';
    const close = quote + hashes;
    const start = i;
    const raw = lang === 'kotlin' && triple;
    const escape = lang === 'swift' ? '\\' + hashes : '\\';
    let k = i + quote.length;
    let segment = k;
    let interpolated = false;
    while (k < n) {
      if (source.startsWith(close, k)) break;
      if (!triple && source[k] === '\n') break;
      if (lang === 'swift' && source.startsWith(escape + '(', k)) {
        blank(segment, k);
        interpolated = true;
        k = code(k + escape.length + 1, ')') + 1;
        segment = k;
        continue;
      }
      if (lang === 'kotlin' && source.startsWith('${', k)) {
        blank(segment, k);
        interpolated = true;
        k = code(k + 2, '}') + 1;
        segment = k;
        continue;
      }
      if (!raw && source.startsWith(escape, k)) { k += escape.length + 1; continue; }
      k++;
    }
    blank(segment, k);
    if (!interpolated) strings.push({ start, value: source.slice(i + quote.length, k) });
    return k + (source.startsWith(close, k) ? close.length : 0);
  }

  code(0);
  return { source, mask: mask.join(''), comments, strings };
}

const SWIFT_KEYWORDS = new Set([
  'struct', 'class', 'enum', 'protocol', 'extension', 'actor', 'func', 'init', 'deinit', 'var', 'let',
  'typealias', 'subscript', 'associatedtype', 'case',
]);
const SWIFT_MODIFIERS = new Set([
  'public', 'open', 'internal', 'private', 'fileprivate', 'package', 'static', 'final', 'override', 'mutating',
  'nonmutating', 'convenience', 'required', 'indirect', 'nonisolated', 'dynamic', 'lazy', 'weak', 'unowned',
  'optional', 'consuming', 'borrowing',
]);
const KOTLIN_KEYWORDS = new Set(['fun', 'class', 'object', 'interface', 'val', 'var', 'typealias', 'constructor']);
const KOTLIN_MODIFIERS = new Set([
  'public', 'private', 'internal', 'protected', 'open', 'final', 'abstract', 'sealed', 'data', 'enum', 'annotation',
  'inner', 'value', 'inline', 'noinline', 'crossinline', 'const', 'lateinit', 'override', 'suspend', 'operator',
  'infix', 'tailrec', 'external', 'companion', 'expect', 'actual',
]);
const TYPE_KINDS = new Set(['struct', 'class', 'enum', 'protocol', 'extension', 'actor', 'object', 'interface']);

const isWordStart = (c) => /[A-Za-z_`]/.test(c);
const WORD = /[A-Za-z0-9_`]+/y;

function wordAt(mask, i) {
  WORD.lastIndex = i;
  return WORD.exec(mask)?.[0] ?? '';
}
const skipSpace = (mask, i) => {
  while (i < mask.length && /\s/.test(mask[i])) i++;
  return i;
};
function matching(mask, i) {
  const open = mask[i];
  const close = { '{': '}', '(': ')', '[': ']' }[open];
  let depth = 0;
  for (let k = i; k < mask.length; k++) {
    if (mask[k] === open) depth++;
    else if (mask[k] === close && --depth === 0) return k;
  }
  return mask.length - 1;
}

const ENDS_OPEN = /(?:->|&&|\|\||\?:|[,:(\[&+\-*/<=.?])$/;
const STARTS_CONTINUATION = /^(?:->|\{|:|\.|\?[.:]|\)|,|=|&|\||\+|-|\*|<|where\b|else\b|throws\b|async\b|rethrows\b)/;

/** Whether the newline at `i` ends the current statement. */
function endsStatement(mask, from, i, openAngle) {
  const before = mask.slice(from, i).trimEnd();
  // `>` closes a generic and ends a line; `->` does not.
  if (ENDS_OPEN.test(before) && !(openAngle && /[?*]$/.test(before))) return false;
  const next = mask.slice(skipSpace(mask, i), skipSpace(mask, i) + 12);
  return !STARTS_CONTINUATION.test(next);
}

/** Where a declaration head ends: at its body, its `=`, or the end of the line. */
function headEnd(mask, from, limit) {
  let depth = 0;
  for (let i = from; i < limit; i++) {
    const c = mask[i];
    if (c === '(' || c === '[') depth++;
    else if (c === ')' || c === ']') depth--;
    else if (depth > 0) continue;
    else if (c === '{') return { end: i, stop: '{' };
    else if (c === ';' || c === '}') return { end: i, stop: ';' };
    else if (c === '=' && !'=<>!'.includes(mask[i - 1]) && mask[i + 1] !== '=') return { end: i, stop: '=' };
    // `Array<Int>= …` does not occur in these sources; `> =` does and is caught above.
    else if (c === '=' && mask[i - 1] === '>' && mask[i - 2] !== '-') return { end: i, stop: '=' };
    else if (c === '\n' && endsStatement(mask, from, i, true)) return { end: i, stop: ';' };
  }
  return { end: limit, stop: ';' };
}

/** The end of an initialiser or expression body that starts after `=`. */
function expressionEnd(mask, from, limit) {
  let depth = 0;
  const start = skipSpace(mask, from);
  for (let i = start; i < limit; i++) {
    const c = mask[i];
    if (c === '(' || c === '[' || c === '{') depth++;
    else if (c === ')' || c === ']' || c === '}') {
      if (depth === 0) return i;
      depth--;
    } else if (depth > 0) continue;
    else if (c === ';') return i;
    else if (c === '\n' && endsStatement(mask, start, i, false)) return i;
  }
  return limit;
}

/** Removes the indentation of the first line from every line. */
function dedent(source, start, end) {
  const lineStart = source.lastIndexOf('\n', start - 1) + 1;
  const indent = /^[ \t]*/.exec(source.slice(lineStart, start))[0].length;
  return source
    .slice(start, end)
    .trimEnd()
    .split('\n')
    .map((line, i) => (i ? line.replace(new RegExp(`^[ \\t]{0,${indent}}`), '') : line).trimEnd())
    .join('\n');
}

/** The `///` lines or `/** *\/` block directly above a declaration. */
function docBefore(file, start) {
  const found = [];
  let cursor = start;
  for (let i = file.comments.length - 1; i >= 0; i--) {
    const comment = file.comments[i];
    if (comment.end > cursor) continue;
    const gap = file.source.slice(comment.end, cursor);
    if (gap.trim() !== '' || (gap.match(/\n/g)?.length ?? 0) > 1) break;
    if (comment.text.startsWith('/**')) {
      if (!found.length) found.unshift(comment.text.replace(/^\/\*\*|\*\/$/g, '').replace(/^[ \t]*\*[ \t]?/gm, ''));
      break;
    }
    if (!comment.text.startsWith('///')) break;
    found.unshift(comment.text.replace(/^\/\/\/ ?/, ''));
    cursor = comment.start;
  }
  return cleanDoc(found.join('\n'));
}

/** Trims blank edges and trailing space; inner indentation (code samples) stays. */
export function cleanDoc(text) {
  const lines = text.replace(/\r/g, '').split('\n').map((l) => l.trimEnd());
  while (lines.length && !lines[0].trim()) lines.shift();
  while (lines.length && !lines.at(-1).trim()) lines.pop();
  if (lines.length) lines[0] = lines[0].trimStart();
  return lines.join('\n');
}

/** Name of a Kotlin or Swift declaration, from the text after its keyword. */
function declName(lang, kind, rest) {
  if (kind === 'init' || kind === 'deinit' || kind === 'subscript' || kind === 'constructor') return kind;
  if (kind === 'extension') return /^\s*([\w.]+)/.exec(rest)?.[1] ?? '';
  if (lang === 'swift') {
    const match = /^\s*(`[^`]+`|[\w]+|[^\s(<]+)/.exec(rest);
    return match?.[1].replace(/`/g, '') ?? '';
  }
  let text = rest.trimStart();
  // Type parameters before the name: `fun <T> AIEMessageScroller(`.
  if (text.startsWith('<')) {
    let depth = 0;
    let k = 0;
    for (; k < text.length; k++) {
      if (text[k] === '<') depth++;
      else if (text[k] === '>' && --depth === 0) break;
    }
    text = text.slice(k + 1).trimStart();
  }
  if (kind === 'fun' || kind === 'val' || kind === 'var') {
    // Drop an extension receiver, then take the last dotted part.
    const head = /^((?:\w+(?:<(?:[^<>()=:]|<(?:[^<>()=:]|<[^<>()=:]*>)*>)*>)?\??\.)*)(\w+|`[^`]+`)/.exec(text);
    return head?.[2].replace(/`/g, '') ?? '';
  }
  return /^(\w+)/.exec(text)?.[1] ?? '';
}

function enumEntries(file, from, limit) {
  const { mask, source } = file;
  const entries = [];
  let depth = 0;
  let start = from;
  let i = from;
  const push = (end) => {
    const code = mask.slice(start, end);
    const bare = code.replace(/@[\w.:]+(\([^()]*\))?/g, (m) => ' '.repeat(m.length));
    const match = /[A-Za-z_]\w*/.exec(bare);
    if (!match) return;
    const body = bare.indexOf('{');
    const textStart = start + (code.length - code.trimStart().length);
    // Comments are removed so an entry's doc does not read as part of it.
    let text = '';
    for (let k = textStart; k < (body < 0 ? end : start + body); k++) {
      const inComment = file.comments.some((c) => k >= c.start && k < c.end);
      if (!inComment) text += source[k];
    }
    text = text.replace(/\s+/g, ' ').trim();
    entries.push({ name: match[0], text: text.length <= 60 ? text : match[0] });
  };
  for (; i < limit; i++) {
    const c = mask[i];
    if (c === '(' || c === '{' || c === '[') depth++;
    else if (c === ')' || c === '}' || c === ']') depth--;
    else if (depth > 0) continue;
    else if (c === ',') {
      push(i);
      start = i + 1;
    } else if (c === ';') break;
  }
  push(i);
  return { entries, end: Math.min(i + 1, limit) };
}

function parseScope(file, lang, from, limit, context) {
  const { mask, source } = file;
  const keywords = lang === 'swift' ? SWIFT_KEYWORDS : KOTLIN_KEYWORDS;
  const modifiers = lang === 'swift' ? SWIFT_MODIFIERS : KOTLIN_MODIFIERS;
  const decls = [];
  let pending = null;
  let mods = [];
  let i = from;
  const reset = () => {
    pending = null;
    mods = [];
  };

  while (i < limit) {
    const c = mask[i];
    if (/\s/.test(c)) { i++; continue; }
    if (c === '@') {
      pending ??= i;
      i++;
      while (i < limit && /[\w.:]/.test(mask[i])) i++;
      if (mask[i] === '(') i = matching(mask, i) + 1;
      else if (mask[i] === '[') i = matching(mask, i) + 1;
      continue;
    }
    if (c === '{' || c === '(' || c === '[') { i = matching(mask, i) + 1; reset(); continue; }
    if (!isWordStart(c)) { i++; reset(); continue; }

    const word = wordAt(mask, i);
    const previous = mask.slice(Math.max(from, i - 40), i).trimEnd().slice(-1);
    const following = wordAt(mask, skipSpace(mask, i + word.length));
    const classModifier = lang === 'swift' && word === 'class' && (following === 'func' || following === 'var');
    const funInterface = lang === 'kotlin' && word === 'fun' && following === 'interface';
    const member = previous === '.' || previous === ':' && mask.slice(0, i).trimEnd().endsWith('::');

    if (!member && (modifiers.has(word) || classModifier || funInterface)) {
      pending ??= i;
      i += word.length;
      const paren = skipSpace(mask, i);
      // `private(set)` narrows the setter only.
      if (lang === 'swift' && mask[paren] === '(') {
        mods.push(`${word}()`);
        i = matching(mask, paren) + 1;
      } else mods.push(word);
      // `companion object` needs no name.
      continue;
    }
    if (member || !keywords.has(word) || (word === 'case' && context.kind !== 'enum')) {
      i += word.length;
      reset();
      continue;
    }

    const start = pending ?? i;
    const head = headEnd(mask, i + word.length, limit);
    const name = declName(lang, word, mask.slice(i + word.length, head.end))
      || (mods.includes('companion') ? 'Companion' : '');
    const isType = TYPE_KINDS.has(word);
    const kind = word === 'class' && mods.includes('enum') ? 'enum' : word;
    let end = head.end;
    let body = null;
    let initialiser = '';
    if (head.stop === '{') {
      body = { from: head.end + 1, to: matching(mask, head.end) };
      end = body.to + 1;
    } else if (head.stop === '=') {
      end = expressionEnd(mask, head.end + 1, limit);
      initialiser = source.slice(head.end + 1, end).trim();
      // `var x: Int = 0 { didSet … }`
    } else if (head.stop === ';') {
      end = Math.max(head.end, i + word.length);
    }

    const explicit = mods.find((m) => ['public', 'open', 'private', 'fileprivate', 'internal', 'package', 'protected'].includes(m));
    const isPublic = lang === 'swift'
      ? explicit ? explicit === 'public' || explicit === 'open' : context.implicitPublic || (word === 'case' && context.publicEnum)
      : !explicit || explicit === 'public';

    let signature = dedent(source, start, head.end);
    // How a delegated property is backed is an implementation detail.
    if (lang === 'kotlin' && (kind === 'val' || kind === 'var')) signature = signature.replace(/\s+by\s[\s\S]*$/, '');
    // A getter's annotations say where a Kotlin property may be read.
    const getter = lang === 'kotlin' && (kind === 'val' || kind === 'var') && head.stop === ';'
      ? /^\s*((?:@[\w.]+\s+)+)get\(\)/.exec(mask.slice(head.end, limit))
      : null;
    if (getter) signature += ` // getter: ${getter[1].trim().replace(/\s+/g, ' ')}`;
    if (head.stop === '=' && (kind === 'val' || kind === 'var' || kind === 'let' || kind === 'case' || kind === 'typealias')) {
      if (kind === 'typealias') signature += ` = ${initialiser}`;
      else if (initialiser && !initialiser.includes('\n') && initialiser.length <= 100) signature += ` = ${initialiser}`;
      else signature += ' = …';
    }
    if (lang === 'swift' && kind === 'var' && head.stop === '{' && !/=\s/.test(signature)) {
      const accessors = mask.slice(body.from, body.to);
      signature += /(^|\n)\s*(nonmutating\s+)?set\b/.test(accessors) ? ' { get set }' : ' { get }';
    }

    const decl = {
      lang,
      kind,
      name,
      mods,
      public: isPublic,
      signature,
      doc: docBefore(file, start),
      start,
      end,
      members: [],
      entries: [],
    };

    if (isType && body) {
      let memberStart = body.from;
      if (lang === 'kotlin' && kind === 'enum') {
        const parsed = enumEntries(file, body.from, body.to);
        decl.entries = parsed.entries;
        memberStart = parsed.end;
      }
      const publicExtension = kind === 'extension' && (mods.includes('public') || mods.includes('open'));
      decl.members = parseScope(file, lang, memberStart, body.to, {
        kind,
        implicitPublic: lang === 'swift' && (publicExtension || (kind === 'protocol' && isPublic)),
        publicEnum: kind === 'enum' && isPublic,
      });
    }
    decls.push(decl);
    i = end > i ? end : i + word.length;
    reset();
  }
  return decls;
}

/** Every declaration in a file, public or not; `members` holds nested ones. */
export function parseNative(source, lang) {
  const file = lex(source, lang);
  return { ...file, lang, decls: parseScope(file, lang, 0, source.length, { kind: 'file' }) };
}

/**
 * The public tree: private declarations and their members are dropped. A Swift
 * extension is kept when it adds a public member.
 */
export function publicDecls(decls) {
  const out = [];
  for (const decl of decls) {
    const members = publicDecls(decl.members);
    if (decl.kind === 'extension') {
      if (members.length) out.push({ ...decl, members });
      continue;
    }
    if (!decl.public || decl.kind === 'deinit') continue;
    // A SwiftUI view's `body` is how it draws, not something callers use.
    if (decl.lang === 'swift' && decl.kind === 'var' && decl.name === 'body') continue;
    out.push({ ...decl, members });
  }
  return out;
}

const docComment = (doc, indent) => {
  if (!doc) return '';
  const lines = doc.split('\n');
  if (lines.length === 1) return `${indent}/** ${doc.replace(/\*\//g, '* /')} */\n`;
  return `${indent}/**\n${lines.map((l) => `${indent} * ${l.replace(/\*\//g, '* /')}`.trimEnd()).join('\n')}\n${indent} */\n`;
};
const indented = (text, indent) => text.split('\n').map((l) => (l ? indent + l : l)).join('\n');

/** One declaration as a code listing: its signature, then public members. */
export function renderDecl(decl, indent = '', { withDoc = false } = {}) {
  const doc = withDoc ? docComment(decl.doc, indent) : '';
  const head = indented(decl.signature, indent);
  if (!decl.members.length && !decl.entries.length) return doc + head;
  const inner = `${indent}    `;
  const parts = [];
  if (decl.entries.length) parts.push(indented(`${decl.entries.map((e) => e.text).join(',\n')}${decl.members.length ? ';' : ''}`, inner));
  let previous = null;
  for (const member of decl.members) {
    const text = renderDecl(member, inner, { withDoc: true });
    // Runs of one-line undocumented members of one kind stay together.
    const oneLine = !member.doc && !text.includes('\n');
    if (oneLine && previous === member.kind) parts[parts.length - 1] += `\n${text}`;
    else parts.push(text);
    previous = oneLine ? member.kind : null;
  }
  return `${doc}${head} {\n${parts.join('\n\n')}\n${indent}}`;
}
