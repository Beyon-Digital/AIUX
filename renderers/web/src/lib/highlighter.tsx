// Vendored from the shadcn/ui registry (radix-nova/use-highlighted-code), MIT. AIUX edits: relative imports,
// lucide icons, design/elements/SPEC.md sizing, motion and portal scoping.
import * as React from "react"
import {
  createHighlighterCore,
  getTokenStyleObject,
  type GrammarState,
  type HighlighterCore,
  type ThemeRegistration,
} from "shiki/core"
import { createJavaScriptRegexEngine } from "shiki/engine/javascript"

// Add the languages you need. Each one loads the first time it is used.
const languages = {
  bash: () => import("shiki/langs/shellscript.mjs"),
  css: () => import("shiki/langs/css.mjs"),
  diff: () => import("shiki/langs/diff.mjs"),
  html: () => import("shiki/langs/html.mjs"),
  javascript: () => import("shiki/langs/javascript.mjs"),
  json: () => import("shiki/langs/json.mjs"),
  jsx: () => import("shiki/langs/jsx.mjs"),
  markdown: () => import("shiki/langs/markdown.mjs"),
  python: () => import("shiki/langs/python.mjs"),
  sql: () => import("shiki/langs/sql.mjs"),
  tsx: () => import("shiki/langs/tsx.mjs"),
  typescript: () => import("shiki/langs/typescript.mjs"),
  yaml: () => import("shiki/langs/yaml.mjs"),
}

const aliases: Record<string, keyof typeof languages> = {
  js: "javascript",
  md: "markdown",
  py: "python",
  sh: "bash",
  shell: "bash",
  shellscript: "bash",
  ts: "typescript",
  yml: "yaml",
  zsh: "bash",
}

const THEME = "aiux-tokens"

function rule(token: string, scope: string[]) {
  const foreground = `var(--${token}, var(--aie-default-${token}))`
  return { scope, settings: { foreground } }
}

// Every colour is a design token, so one theme serves light and dark.
const theme: ThemeRegistration = {
  name: THEME,
  colors: {
    "editor.foreground": "var(--foreground, var(--aie-default-foreground))",
    "editor.background": "var(--background, var(--aie-default-background))",
    "terminal.ansiBlack": "var(--foreground, var(--aie-default-foreground))",
    "terminal.ansiRed": "var(--destructive, var(--aie-default-destructive))",
    "terminal.ansiGreen": "var(--success, var(--aie-default-success))",
    "terminal.ansiYellow": "var(--warning, var(--aie-default-warning))",
    "terminal.ansiBlue": "var(--syntax-number, var(--aie-default-syntax-number))",
    "terminal.ansiMagenta": "var(--syntax-function, var(--aie-default-syntax-function))",
    "terminal.ansiCyan": "var(--syntax-string, var(--aie-default-syntax-string))",
    "terminal.ansiWhite": "var(--muted-foreground, var(--aie-default-muted-foreground))",
    "terminal.ansiBrightBlack": "var(--muted-foreground, var(--aie-default-muted-foreground))",
    "terminal.ansiBrightRed": "var(--destructive, var(--aie-default-destructive))",
    "terminal.ansiBrightGreen": "var(--success, var(--aie-default-success))",
    "terminal.ansiBrightYellow": "var(--warning, var(--aie-default-warning))",
    "terminal.ansiBrightBlue": "var(--syntax-number, var(--aie-default-syntax-number))",
    "terminal.ansiBrightMagenta": "var(--syntax-function, var(--aie-default-syntax-function))",
    "terminal.ansiBrightCyan": "var(--syntax-string, var(--aie-default-syntax-string))",
    "terminal.ansiBrightWhite": "var(--foreground, var(--aie-default-foreground))",
  },
  settings: [
    rule("syntax-comment", ["comment", "punctuation.definition.comment"]),
    rule("syntax-keyword", ["keyword", "storage"]),
    rule("syntax-string", ["string", "punctuation.definition.string"]),
    rule("syntax-number", [
      "constant",
      "support.constant",
      "variable.language",
    ]),
    rule("syntax-function", ["entity.name.function", "support.function"]),
    rule("syntax-type", [
      "entity.name.type",
      "entity.name.class",
      "entity.name.tag",
      "entity.other.inherited-class",
      "support.type",
      "support.class",
    ]),
    rule("success", ["markup.inserted"]),
    rule("destructive", ["markup.deleted"]),
  ],
}

let highlighter: Promise<HighlighterCore> | undefined

function getHighlighter() {
  highlighter ??= createHighlighterCore({
    themes: [theme],
    langs: [],
    engine: createJavaScriptRegexEngine({ forgiving: true }),
  })

  return highlighter
}

function getLanguage(language: string) {
  const name = language.toLowerCase()

  if (name === "ansi") {
    return name
  }

  if (name in languages) {
    return name as keyof typeof languages
  }

  return aliases[name] ?? null
}

function toReactStyle(style: Record<string, string>): React.CSSProperties {
  return Object.fromEntries(
    Object.entries(style).map(([key, value]) => [
      key.replace(/-(\w)/g, (_, c: string) => c.toUpperCase()),
      value,
    ])
  )
}

// Loads a language and returns a highlighter for it, or null for a language
// that is not listed.
export async function loadHighlighter(language: string) {
  const lang = getLanguage(language)

  if (!lang) {
    return null
  }

  const shiki = await getHighlighter()

  if (lang !== "ansi" && !shiki.getLoadedLanguages().includes(lang)) {
    await shiki.loadLanguage(languages[lang])
  }

  return {
    // Returns one React node per line, and the grammar state after the last
    // line. Pass that state back to continue where the code left off.
    highlight(code: string, state?: GrammarState) {
      const tokenize = (text: string) =>
        shiki.codeToTokens(text, {
          lang,
          theme: THEME,
          ...(state ? { grammarState: state } : {}),
        }).tokens

      // ANSI has no grammar state, so each line is tokenized on its own and
      // gets the same colors whether it arrives in one piece or streams.
      const tokens =
        lang === "ansi"
          ? code.split("\n").flatMap((line) => tokenize(line))
          : tokenize(code)

      return {
        lines: tokens.map((line) =>
          line.map((token, index) => (
            <span
              key={index}
              style={toReactStyle(getTokenStyleObject(token))}
            >
              {token.content}
            </span>
          ))
        ),
        state: shiki.getLastGrammarState(tokens),
      }
    },
  }
}

// Returns one React node per line, or null for a language that is not listed.
export async function highlightCode(code: string, language: string) {
  const highlighter = await loadHighlighter(language)

  return highlighter ? highlighter.highlight(code).lines : null
}
