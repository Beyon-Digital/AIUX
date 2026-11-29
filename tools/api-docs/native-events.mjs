// The actions a SwiftUI or Compose element can emit: action strings reachable
// from the declarations in its file, following references between declarations.
// Static members are their own nodes, so using one helper of a type does not
// claim every event that type can build.

const TYPES = new Set(['struct', 'class', 'enum', 'protocol', 'actor', 'object', 'interface']);

function buildGraph(files, actions) {
  const nodes = new Map();
  const byName = new Map();
  const declaredIn = new Map();
  for (const file of files) {
    for (const decl of file.parsed.decls) if (TYPES.has(decl.kind)) declaredIn.set(decl.name, file.path);
  }

  const node = (key, file, type) => {
    let found = nodes.get(key);
    if (!found) nodes.set(key, (found = { file, type, ranges: [] }));
    return found;
  };
  const add = (name, file, decl, { hidden = false, type = '', holes = [] } = {}) => {
    const key = hidden ? `${file.path}#${name}` : name;
    const target = node(key, file.path, type);
    // The node covers the declaration minus the static members split off it.
    let from = decl.start;
    for (const hole of holes) {
      target.ranges.push({ file, from, to: hole.start });
      from = hole.end;
    }
    target.ranges.push({ file, from, to: decl.end });
    if (!hidden) byName.set(name, key);
  };
  const isStatic = (member) => member.mods.includes('static') || member.mods.includes('class()');
  const statics = (decl) =>
    decl.members.flatMap((m) => (m.mods.includes('companion') ? m.members : isStatic(m) ? [m] : []));
  const holesOf = (decl) =>
    decl.members.filter((m) => m.mods.includes('companion') || isStatic(m)).sort((a, b) => a.start - b.start);

  for (const file of files) {
    for (const decl of file.parsed.decls) {
      const hidden = decl.mods.includes('private') || decl.mods.includes('fileprivate');
      if (decl.kind === 'extension') {
        const home = declaredIn.get(decl.name) === file.path;
        const split = new Set(statics(decl));
        for (const member of decl.members) {
          if (split.has(member)) add(`${decl.name}.${member.name}`, file, member, { type: decl.name });
          else if (home) add(decl.name, file, member, { type: decl.name });
          else add(member.name, file, member, { type: decl.name });
        }
        continue;
      }
      add(decl.name, file, decl, { hidden, type: decl.name, holes: holesOf(decl) });
      for (const member of statics(decl)) {
        add(`${decl.name}.${member.name}`, file, member, { type: decl.name });
      }
    }
  }

  for (const [key, target] of nodes) {
    target.own = new Set();
    target.refs = new Set();
    for (const { file, from, to } of target.ranges) {
      for (const string of file.parsed.strings) {
        if (string.start >= from && string.start < to && Object.hasOwn(actions, string.value)) target.own.add(string.value);
      }
      const code = file.parsed.mask.slice(from, to);
      for (const match of code.matchAll(/(?<![\w])([A-Za-z_]\w*)(?=(?:\s*\.\s*([A-Za-z_]\w*))?)/g)) {
        const [, name, member] = match;
        const owner = name === 'Self' ? target.type : name;
        for (const candidate of [
          member && `${owner}.${member}`,
          `${file.path}#${name}`,
          byName.get(name),
          // An unqualified sibling static.
          target.type && `${target.type}.${name}`,
        ]) {
          if (candidate && candidate !== key && nodes.has(candidate)) target.refs.add(candidate);
        }
      }
    }
  }
  return nodes;
}

/** `files` are `{ path, parsed }`; returns the actions per path in `roots`. */
export function nativeEvents(files, roots, actions) {
  const nodes = buildGraph(files, actions);
  const result = new Map();
  for (const root of roots) {
    const found = new Set();
    const queue = [...nodes.keys()].filter((key) => nodes.get(key).file === root);
    const seen = new Set(queue);
    while (queue.length) {
      const current = nodes.get(queue.pop());
      for (const action of current.own) found.add(action);
      for (const next of current.refs) {
        if (seen.has(next)) continue;
        seen.add(next);
        queue.push(next);
      }
    }
    result.set(root, found);
  }
  return result;
}
