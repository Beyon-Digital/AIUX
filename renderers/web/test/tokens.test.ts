import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { afterEach, describe, expect, it } from "vitest";

// The design tokens must never overwrite a host page's variables, and must reach
// AIUX's elements both in a document and in a shadow root. jsdom does not resolve
// custom properties, so the token rules of the built stylesheet are applied here:
// they all have zero specificity (`:where`), so the last matching rule wins.

const here = dirname(fileURLToPath(import.meta.url));
const builtCss = readFileSync(join(here, "../dist/styles.css"), "utf8");

const TOKENS = [
  "background", "foreground", "card", "card-foreground", "popover",
  "popover-foreground", "primary", "primary-foreground", "secondary",
  "secondary-foreground", "muted", "muted-foreground", "accent",
  "accent-foreground", "destructive", "success", "warning", "border", "input",
  "ring", "radius", "syntax-keyword", "syntax-string", "syntax-comment",
  "syntax-number", "syntax-function", "syntax-type",
];

interface Declaration {
  property: string;
  value: string;
  /** Enclosing rule heads, outermost first. */
  path: string[];
}

function declarations(css: string): Declaration[] {
  const found: Declaration[] = [];
  const path: string[] = [];
  let text = "";
  let quote = "";
  const declare = () => {
    const match = /^\s*(--[\w-]+)\s*:([\s\S]*)$/.exec(text);
    if (match) found.push({ property: match[1]!, value: match[2]!.trim(), path: [...path] });
    text = "";
  };
  for (const char of css.replace(/\/\*[\s\S]*?\*\//g, "")) {
    if (quote) {
      if (char === quote) quote = "";
      text += char;
    } else if (char === '"' || char === "'") {
      quote = char;
      text += char;
    } else if (char === "{") {
      path.push(text.trim().replace(/\s+/g, " "));
      text = "";
    } else if (char === "}") {
      declare();
      path.pop();
    } else if (char === ";") {
      declare();
    } else {
      text += char;
    }
  }
  return found;
}

const DARK_MEDIA = "@media (prefers-color-scheme: dark)";

/** `getPropertyValue(--name, --aie-default-name)` as a browser would resolve it. */
function resolver(css: string, systemDark: boolean) {
  const defaults = declarations(css).filter((d) => d.property.startsWith("--aie-default-"));
  const declared = (element: Element, property: string) => {
    let value: string | undefined;
    for (const rule of defaults) {
      if (rule.property !== property) continue;
      const selector = rule.path.at(-1)!;
      if (rule.path.includes(DARK_MEDIA) && !systemDark) continue;
      if (element.matches(selector)) value = rule.value;
    }
    return value;
  };
  const inherited = (element: Element, read: (e: Element) => string | undefined) => {
    for (let node: Element | undefined = element; node; ) {
      const value = read(node);
      if (value) return value;
      const root = node.getRootNode();
      node = node.parentElement ?? ("host" in root ? (root as ShadowRoot).host : undefined);
    }
    return undefined;
  };
  return (element: Element, name: string) =>
    inherited(element, (e) => (e as HTMLElement).style.getPropertyValue(`--${name}`) || undefined) ??
    inherited(element, (e) => declared(e, `--aie-default-${name}`));
}

const LIGHT = "oklch(1 0 0)";
const DARK = "oklch(0.145 0 0)";

afterEach(() => {
  document.body.innerHTML = "";
  document.documentElement.className = "";
});

describe("design tokens: the host page", () => {
  const all = declarations(builtCss).filter(
    // `@property` fallbacks for browsers without it.
    (d) => !d.path.some((head) => head.startsWith("@layer properties") || head.startsWith("@property")),
  );

  it("declares only AIUX's own names on the page root", () => {
    const onPage = all.filter((d) =>
      d.path.some((head) => /(^|[\s,(])(:root|:host|html|body)\b|^\.(dark|light)$|^\*/.test(head)),
    );
    expect(onPage.length).toBeGreaterThan(0);
    expect(onPage.filter((d) => !d.property.startsWith("--aie-collapse-"))).toEqual([]);
  });

  it("declares token names only on AIUX conversation roots", () => {
    const named = all.filter(
      (d) => TOKENS.includes(d.property.slice(2)) && !d.path[0]!.startsWith("@theme"),
    );
    expect(named.filter((d) => !/^\.aiux\.(light|dark)$/.test(d.path.at(-1)!))).toEqual([]);
  });

  it("reads every token with its AIUX default as fallback", () => {
    const bare = new RegExp(`var\\(--(${TOKENS.join("|")})\\)`, "g");
    expect(builtCss.match(bare)).toBeNull();
    for (const name of TOKENS.filter((token) => !token.startsWith("syntax-"))) {
      expect(builtCss).toContain(`--aie-default-${name}:`);
    }
  });

  it("leaves Tailwind's theme variables to the host", () => {
    expect(all.filter((d) => /^--(spacing|text-|font-|container-|leading-|blur-)/.test(d.property))).toEqual([]);
    expect(builtCss).not.toContain("var(--spacing)");
    expect(builtCss).toContain("@keyframes spin");
  });
});

/** Where AIUX renders: the page, or a shadow root under a host element. */
const containers = {
  "a document": () => {
    const host = document.body.appendChild(document.createElement("div"));
    return { host, tree: host as ParentNode & Node, css: builtCss };
  },
  "a shadow root": () => {
    const host = document.body.appendChild(document.createElement("div"));
    return { host, tree: host.attachShadow({ mode: "open" }) as ParentNode & Node, css: builtCss };
  },
  // A host that moves `:root` to `:host` and drops the dark-scheme blocks.
  "a rewritten shadow root": () => {
    const host = document.body.appendChild(document.createElement("div"));
    return {
      host,
      tree: host.attachShadow({ mode: "open" }) as ParentNode & Node,
      css: builtCss.replace(/:root\b/g, ":host"),
    };
  },
};

describe.each(Object.entries(containers))("design tokens in %s", (_, create) => {
  const mount = (markup: string) => {
    const container = create();
    const wrapper = document.createElement("div");
    wrapper.innerHTML = markup;
    container.tree.appendChild(wrapper);
    const target = wrapper.querySelector("[data-target]")!;
    return { ...container, target };
  };

  it.each([
    ["an element root", '<div class="aie" data-target></div>', false, LIGHT],
    ["inside an element root", '<div class="aie"><b data-target></b></div>', false, LIGHT],
    ["a conversation root", '<div class="aiux" data-target></div>', false, LIGHT],
    ["the system scheme", '<div class="aie" data-target></div>', true, DARK],
    ["a forced light root", '<div class="aie light" data-target></div>', true, LIGHT],
    ["under a light parent", '<div class="light"><div class="aie" data-target></div></div>', true, LIGHT],
    ["a forced dark root", '<div class="aie dark" data-target></div>', false, DARK],
    ["under a dark parent", '<div class="dark"><div class="aie" data-target></div></div>', false, DARK],
    ["light inside a dark parent", '<div class="dark"><div class="aie light" data-target></div></div>', false, LIGHT],
    ["a portal wrapper's child", '<div class="aie dark" style="display: contents"><div class="aie" data-target></div></div>', false, DARK],
  ])("resolves the defaults on %s", (_, markup, systemDark, expected) => {
    const { target, css } = mount(markup);
    expect(resolver(css, systemDark)(target, "background")).toBe(expected);
  });

  it("lets a variable the host sets on an ancestor win", () => {
    const { host, target, css } = mount('<div class="aie"><b data-target></b></div>');
    host.style.setProperty("--background", "papayawhip");
    expect(resolver(css, false)(target, "background")).toBe("papayawhip");
    expect(resolver(css, false)(target, "foreground")).toBe("oklch(0.145 0 0)");
  });

  it("lets the variables a theme sets on the element root win", () => {
    const { target, css } = mount('<div class="aie dark" style="--background: teal" data-target></div>');
    expect(resolver(css, false)(target, "background")).toBe("teal");
  });

  it("gives the page outside AIUX no tokens", () => {
    const { host, css } = mount('<div class="aie" data-target></div>');
    for (const element of [document.documentElement, document.body, host]) {
      expect(resolver(css, true)(element, "background")).toBeUndefined();
    }
  });
});
