---
name: ast-grep
description: Search or rewrite code by its syntax tree with ast-grep. Use instead of grep or rg when the match depends on code structure (calls with any arguments, a method inside a class, an import of a name, every caller of a function), when text search gives false hits from comments or strings, and for mechanical refactors across many files.
---

# ast-grep

`ast-grep` (also installed as `sg`) matches code patterns written in the
target language itself. `$NAME` matches one node, `$$$ARGS` matches any number
of nodes, and `$_` matches one node without capturing it. Whitespace and
formatting don't matter.

## Search

```sh
ast-grep run -p 'Rails.logger.info($MSG)' -l ruby app/
ast-grep run -p 'useEffect($FN, [])' -l tsx src/
ast-grep run -p 'def $NAME(self, $$$ARGS): $$$BODY' -l python .
ast-grep run -p 'fetch($URL, $$$)' -l ts --json=compact .   # machine-readable
```

- Always pass `-l <lang>` (ruby, python, rust, ts, tsx, js, go, …).
- A pattern must parse as valid code on its own. If it doesn't match what you
  expect, inspect it with `--debug-query=ast` and compare with the target.
- Limit files by passing paths, or exclude with `--globs '!**/spec/**'` (globs match from the search root).

## Context-dependent matches

For "X inside Y" or "X not followed by Y", use an inline YAML rule:

```sh
ast-grep scan --inline-rules '
id: logger-in-method
language: ruby
rule:
  pattern: Rails.logger.info($MSG)
  inside:
    kind: method
    stopBy: end' app/
```

Relational keys: `inside`, `has`, `follows`, `precedes` (add `stopBy: end` to
search all ancestors or descendants). Combine with `all`, `any`, `not`. Node
kinds come from the language's tree-sitter grammar; find them with
`--debug-query=cst`.

## Rewrite

```sh
ast-grep run -p 'puts $X' -r 'logger.debug($X)' -l ruby app/      # preview as a diff
ast-grep run -p 'puts $X' -r 'logger.debug($X)' -l ruby -U app/   # apply to every match
```

Preview first, apply with `-U`, then run the project's tests and linter.

## Outline

`ast-grep outline <path>` lists the classes, methods, imports and exports of
files: a quick map of an unfamiliar codebase (`--json` for structured output).

Reference: https://ast-grep.github.io/reference/cli.html
