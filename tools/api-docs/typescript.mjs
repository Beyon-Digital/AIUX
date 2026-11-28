// TypeScript side of the API reference: data model tables, exported signatures
// and the actions each web element can emit. Uses the compiler installed for
// the web renderer, so the generator adds no dependency of its own.
import { createRequire } from 'node:module';
import { relative, resolve, sep } from 'node:path';
import { cleanDoc } from './native.mjs';

const ELEMENTS_TS = 'adapters/shared/src/elements.ts';

export function loadTypeScript(root) {
  return createRequire(resolve(root, 'renderers/web/package.json'))('typescript');
}

export function createContext(root, entryFiles) {
  const ts = loadTypeScript(root);
  const program = ts.createProgram(entryFiles.map((f) => resolve(root, f)), {
    target: ts.ScriptTarget.ES2022,
    module: ts.ModuleKind.ESNext,
    moduleResolution: ts.ModuleResolutionKind.Bundler,
    jsx: ts.JsxEmit.ReactJSX,
    strict: true,
    noEmit: true,
    skipLibCheck: true,
    types: [],
    baseUrl: root,
    paths: {
      '@beyond-digital/aiux-protocol-types/elements': [ELEMENTS_TS],
      '@beyond-digital/aiux-web/elements': ['renderers/web/src/elements/index.ts'],
      '@beyond-digital/aiux-core': ['bindings/wasm/js/src/index.ts'],
    },
  });
  const checker = program.getTypeChecker();
  const rel = (file) => relative(root, file).split(sep).join('/');
  const source = (path) => {
    const found = program.getSourceFile(resolve(root, path));
    if (!found) throw new Error(`TypeScript source not found: ${path}`);
    return found;
  };
  return { ts, program, checker, root, rel, source };
}

const resolveAlias = ({ ts, checker }, symbol) =>
  symbol.flags & ts.SymbolFlags.Alias ? checker.getAliasedSymbol(symbol) : symbol;

/** Every export of a module, in declaration order, with aliases followed. */
export function moduleExports(context, path) {
  const { checker, rel } = context;
  const module = checker.getSymbolAtLocation(context.source(path));
  if (!module) return [];
  return checker
    .getExportsOfModule(module)
    .map((symbol) => {
      const target = resolveAlias(context, symbol);
      const declarations = target.declarations ?? [];
      const first = declarations[0];
      const file = first ? rel(first.getSourceFile().fileName) : '';
      // A third-party re-export names its package; installed paths and
      // declarations differ between installs.
      const external = /.*node_modules\/((?:@[^/]+\/)?[^/]+)/.exec(file)?.[1];
      return {
        name: symbol.name,
        declarations,
        external,
        file: external ? '' : file,
        pos: external ? 0 : first?.pos ?? 0,
      };
    })
    .sort((a, b) => compare(a.file, b.file) || a.pos - b.pos || compare(a.name, b.name));
}

export const compare = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

function jsDoc(ts, node) {
  const target = ts.isVariableDeclaration(node) ? node.parent.parent : node;
  const text = target.getSourceFile().text;
  const block = (ts.getLeadingCommentRanges(text, target.pos) ?? [])
    .map((r) => text.slice(r.pos, r.end))
    .filter((c) => c.startsWith('/**'))
    .at(-1);
  return block ? cleanDoc(block.replace(/^\/\*\*|\*\/$/g, '').replace(/^[ \t]*\*[ \t]?/gm, '')) : '';
}

/** Source text of `node` up to `end`, without the declaration's indentation. */
function textOf(node, end = node.end) {
  const file = node.getSourceFile();
  const start = node.getStart(file);
  const lineStart = file.text.lastIndexOf('\n', start - 1) + 1;
  const indent = /^[ \t]*/.exec(file.text.slice(lineStart, start))[0].length;
  return file.text
    .slice(start, end)
    .trimEnd()
    .split('\n')
    .map((line, i) => (i ? line.replace(new RegExp(`^[ \\t]{0,${indent}}`), '') : line).trimEnd())
    .join('\n');
}

/** The variant names, their options and the defaults of a `cva` call, without class strings. */
function cvaOptions(ts, call) {
  const config = call.arguments[1];
  if (!config || !ts.isObjectLiteralExpression(config)) return '';
  const property = (object, name) =>
    object.properties.find((p) => ts.isPropertyAssignment(p) && p.name.getText() === name)?.initializer;
  const variants = property(config, 'variants');
  if (!variants) return '';
  const lines = variants.properties.map((variant) => {
    const options = variant.initializer.properties.map((o) => o.name.getText().replace(/^["']|["']$/g, ''));
    return `    ${variant.name.getText()}: ${options.map((o) => JSON.stringify(o)).join(' | ')},`;
  });
  const defaults = property(config, 'defaultVariants');
  const initial = defaults ? `\n  defaultVariants: ${defaults.getText().replace(/\s+/g, ' ').replace(/,(?= })/, '')},` : '';
  return `{\n  variants: {\n${lines.join('\n')}\n  },${initial}\n}`;
}

function signatureOf(context, node) {
  const { ts } = context;
  if (ts.isFunctionDeclaration(node)) return textOf(node, node.body?.pos ?? node.end);
  if (ts.isVariableDeclaration(node)) {
    const keyword = node.parent.flags & ts.NodeFlags.Const ? 'const' : 'let';
    const name = node.name.getText();
    const type = node.type ? `: ${textOf(node.type)}` : '';
    const head = `export ${keyword} ${name}${type}`;
    const value = node.initializer;
    if (!value) return head;
    if (ts.isArrowFunction(value) || ts.isFunctionExpression(value)) {
      const text = textOf(value, value.body.pos).replace(/\s*=>$/, ' => …');
      return `${head} = ${text}`;
    }
    const text = textOf(value);
    if (!text.includes('\n') && text.length <= 100) return `${head} = ${text}`;
    const variants = ts.isCallExpression(value) && value.expression.getText() === 'cva' && cvaOptions(ts, value);
    if (variants) return `${head} = cva(…, ${variants})`;
    if (ts.isCallExpression(value)) {
      const typeArgs = value.typeArguments ? `<${value.typeArguments.map((t) => textOf(t)).join(', ')}>` : '';
      return `${head} = ${value.expression.getText()}${typeArgs}(…)`;
    }
    return `${head} = …`;
  }
  if (ts.isClassDeclaration(node)) {
    const open = node.getSourceFile().text.indexOf('{', node.heritageClauses?.end ?? node.name?.end ?? node.pos);
    const members = node.members
      .filter((m) => !(ts.getCombinedModifierFlags(m) & ts.ModifierFlags.Private) && !(m.name && ts.isPrivateIdentifier(m.name)))
      .map((m) => `  ${textOf(m, m.body?.pos ?? m.end)}`);
    return `${textOf(node, open)} {\n${members.join('\n')}\n}`;
  }
  return textOf(node);
}

/** Unexported types in the same file that a signature mentions, so props stay readable. */
function localTypes(context, node, exported) {
  const { ts, checker } = context;
  const found = new Map();
  const visit = (current) => {
    if (ts.isBlock(current)) return;
    if (ts.isIdentifier(current)) {
      const symbol = checker.getSymbolAtLocation(current);
      for (const declaration of symbol?.declarations ?? []) {
        if (
          (ts.isTypeAliasDeclaration(declaration) || ts.isInterfaceDeclaration(declaration))
          && declaration.getSourceFile() === node.getSourceFile()
          && !(ts.getCombinedModifierFlags(declaration) & ts.ModifierFlags.Export)
          && !exported.has(declaration.name.text)
          && !found.has(declaration)
        ) {
          found.set(declaration, textOf(declaration));
          visit(declaration);
        }
      }
    }
    ts.forEachChild(current, visit);
  };
  visit(node);
  found.delete(node);
  return [...found].sort(([a], [b]) => a.pos - b.pos).map(([, text]) => text);
}

/** `{ name, doc, signature, file }` for one module export. */
export function renderExport(context, item, exportedNames) {
  if (item.external) {
    return {
      name: item.name,
      doc: `Re-exported from \`${item.external}\`; see that package for its signature.`,
      signature: `export { ${item.name} } from "${item.external}"`,
      file: '',
    };
  }
  const parts = [];
  const locals = [];
  let doc = '';
  for (const node of item.declarations) {
    // Overload implementations are not part of the public signature.
    if (context.ts.isFunctionDeclaration(node) && node.body && item.declarations.length > 1) continue;
    doc ||= jsDoc(context.ts, node);
    parts.push(signatureOf(context, node));
    locals.push(...localTypes(context, node, exportedNames));
  }
  const extra = [...new Set(locals)];
  if (extra.length) parts.push(`// Types used above, declared in the same file.\n${extra.join('\n')}`);
  return { name: item.name, doc, signature: parts.join('\n\n'), file: item.file };
}

// Data model.

const oneLine = (text) =>
  text.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\s+/g, ' ').replace(/^\| /, '').trim();

/** Named declarations of `elements.ts`. */
function protocolTypes(context) {
  const { ts } = context;
  const out = new Map();
  for (const node of context.source(ELEMENTS_TS).statements) {
    if (ts.isInterfaceDeclaration(node) || ts.isTypeAliasDeclaration(node)) out.set(node.name.text, node);
  }
  return out;
}

export function protocolTypeNames(context) {
  return [...protocolTypes(context).keys()];
}

/**
 * The tables for a data type and everything it refers to. Types in `stopAt`
 * (other elements' data) are linked, not repeated.
 * Returns `[{ title, doc, kind: 'object' | 'alias' | 'variants', rows | text, name }]`.
 */
export function dataModel(context, rootName, stopAt = new Set()) {
  const { ts, checker } = context;
  const types = protocolTypes(context);
  const queue = [rootName];
  const seen = new Set(queue);
  const tables = [];
  const links = new Set();
  const enqueue = (name) => {
    if (!types.has(name) || seen.has(name)) return;
    if (stopAt.has(name)) {
      links.add(name);
      return;
    }
    seen.add(name);
    queue.push(name);
  };
  const references = (node) => {
    if (ts.isTypeReferenceNode(node)) enqueue(node.typeName.getText());
    if (ts.isExpressionWithTypeArguments(node)) enqueue(node.expression.getText());
    ts.forEachChild(node, references);
  };
  const unwrap = (node) => {
    let current = node;
    let array = false;
    for (;;) {
      if (ts.isParenthesizedTypeNode(current)) current = current.type;
      else if (ts.isArrayTypeNode(current)) {
        current = current.elementType;
        array = true;
      } else return { node: current, array };
    }
  };

  const objectTable = (title, type, doc, name, source) => {
    const rows = [];
    const nested = [];
    // Source order; an intersection or `Omit` would otherwise shuffle fields.
    const properties = checker
      .getPropertiesOfType(type)
      .map((property) => [property, property.declarations?.find(ts.isPropertySignature)])
      .filter(([, declaration]) => declaration?.type)
      .sort(([, a], [, b]) => a.pos - b.pos);
    for (const [property, declaration] of properties) {
      const inner = unwrap(declaration.type);
      let typeText = oneLine(declaration.type.getText());
      if (ts.isTypeLiteralNode(inner.node) || ts.isIntersectionTypeNode(inner.node)) {
        const child = `${title}.${property.name}${inner.array ? '[]' : ''}`;
        typeText = `object${inner.array ? '[]' : ''}`;
        nested.push([child, inner.node]);
      } else references(declaration.type);
      rows.push({
        field: property.name,
        type: typeText,
        required: !declaration.questionToken,
        doc: ts.displayPartsToString(property.getDocumentationComment(checker)).trim(),
      });
    }
    tables.push({ kind: 'object', title, name, doc, rows, source });
    for (const [child, node] of nested) {
      const source = ts.isIntersectionTypeNode(node) ? oneLine(node.getText()) : '';
      objectTable(child, checker.getTypeFromTypeNode(node), '', undefined, source);
    }
  };

  while (queue.length) {
    const name = queue.shift();
    const node = types.get(name);
    if (!node) throw new Error(`${ELEMENTS_TS} has no type ${name}`);
    const doc = jsDoc(ts, node);
    if (ts.isInterfaceDeclaration(node)) {
      objectTable(name, checker.getTypeAtLocation(node), doc, name);
    } else if (ts.isUnionTypeNode(node.type) && node.type.types.some((t) => !ts.isLiteralTypeNode(t))) {
      const rows = node.type.types.map((member) => {
        references(member);
        return oneLine(unwrap(member).node.getText());
      });
      tables.push({ kind: 'variants', title: name, name, doc, rows });
    } else if (ts.isTypeLiteralNode(node.type) || ts.isIntersectionTypeNode(node.type)) {
      objectTable(name, checker.getTypeAtLocation(node), doc, name);
    } else {
      references(node.type);
      tables.push({ kind: 'alias', title: name, name, doc, text: oneLine(node.type.getText()) });
    }
  }
  return { tables, links: [...links].sort(compare) };
}

// Web events.

/**
 * `Response` only raises a citation event when it is given `sources`, so a call
 * site that passes neither `sources` nor a spread cannot emit it.
 */
const PROP_GATED = [{ component: 'Response', prop: 'sources', action: 'aiux.citation.open' }];

/** For each element file, the actions reachable from its top-level declarations. */
export function webEvents(context, files, actions) {
  const { ts, checker, rel } = context;
  const directory = 'renderers/web/src/elements/';
  const nodes = new Map();
  const owner = (declaration) => {
    let current = declaration;
    while (current.parent && !ts.isSourceFile(current.parent)) current = current.parent;
    return current.parent && rel(current.parent.fileName).startsWith(directory) ? current : undefined;
  };

  for (const file of context.program.getSourceFiles()) {
    if (!rel(file.fileName).startsWith(directory)) continue;
    for (const statement of file.statements) {
      if (ts.isImportDeclaration(statement) || ts.isExportDeclaration(statement)) continue;
      const own = new Set();
      const edges = [];
      const visit = (node) => {
        if (ts.isStringLiteralLike(node) && Object.hasOwn(actions, node.text)) own.add(node.text);
        // A closing tag repeats the opening one.
        if (ts.isJsxClosingElement(node)) return;
        if (ts.isIdentifier(node)) {
          let symbol = checker.getSymbolAtLocation(node);
          if (node.parent && ts.isShorthandPropertyAssignment(node.parent)) {
            symbol = checker.getShorthandAssignmentValueSymbol(node.parent);
          }
          if (symbol) {
            const target = resolveAlias(context, symbol);
            for (const declaration of target.declarations ?? []) {
              const top = owner(declaration);
              if (!top || top === statement) continue;
              const element = node.parent;
              const blocked = [];
              if ((ts.isJsxOpeningElement(element) || ts.isJsxSelfClosingElement(element)) && element.tagName === node) {
                for (const gate of PROP_GATED) {
                  const passes = element.attributes.properties.some(
                    (a) => ts.isJsxSpreadAttribute(a) || a.name.getText() === gate.prop,
                  );
                  if (target.name === gate.component && !passes) blocked.push(gate.action);
                }
              }
              edges.push({ to: top, blocked });
            }
          }
        }
        ts.forEachChild(node, visit);
      };
      visit(statement);
      nodes.set(statement, { file: rel(file.fileName), own, edges });
    }
  }

  const result = new Map();
  for (const path of files) {
    const found = new Set();
    const visited = new Map();
    const walk = (statement, blocked) => {
      const key = [...blocked].sort(compare).join();
      const keys = visited.get(statement) ?? visited.set(statement, new Set()).get(statement);
      if (keys.has(key)) return;
      keys.add(key);
      const node = nodes.get(statement);
      if (!node) return;
      for (const action of node.own) if (!blocked.has(action)) found.add(action);
      for (const edge of node.edges) walk(edge.to, new Set([...blocked, ...edge.blocked]));
    };
    for (const [statement, node] of nodes) if (node.file === path) walk(statement, new Set());
    result.set(path, found);
  }
  return result;
}
