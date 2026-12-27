# Changelog

All notable changes to hangar.nvim are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.6.2] - 2026-12-27

### Fixed

- A disabled linter no longer leaves its diagnostics in the buffers. hangar also clears the result of a run that ends after the disable.
- A disabled parser stops its highlighting also in a buffer whose filetype has another language.

## [0.6.1] - 2026-12-27

### Fixed

- Space enables a tool that is available from `PATH` without an installation of its Mason package. The `manual` policy no longer refuses such a tool.
- A debug adapter that is a function shows `Available from PATH` when an executable of its Mason package is on `PATH`, such as `netcoredbg` for `coreclr`.

## [0.6.0] - 2026-12-27

### Added

- A tool that Mason did not install shows `Available from PATH` without a warning when its command is on `PATH`. This covers LSP servers before their first buffer, formatters, linters and debug adapters. A command that proves nothing still shows `Not installed`, such as a function or an interpreter.

### Changed

- The message after an enable of an LSP server reports the result: attached, not attached yet, not enabled by your configuration, or started by a plugin. It no longer asks you to reopen the file.

### Fixed

- Wrapped rows in the details pane keep the left padding.

## [0.5.2] - 2026-12-11

### Fixed

- A disabled LSP server no longer keeps its client and its diagnostics when the server ignores the `exit` notification. hangar now ends the server process after 1 s, or after the client's own `exit_timeout`.
- The disable message is now `<name> stopped`. It no longer says that the change takes full effect in the next session.
- The view counts one tool as `1 tool`, in the scope line and in a filetype group.

## [0.5.1] - 2026-12-11

### Fixed

- An LSP server with a live client and no Mason package, such as a server from `PATH`, no longer shows `Not installed` with a warning. Details keep `Installation: Not installed`.

## [0.5.0] - 2026-11-11

### Changed

- **Breaking:** `<C-l>` replaces the default `K` binding for details. `<C-h>` returns to the list in every layout. To retain `K`, assign it to the `details` action in `ui.mappings`.
- Setup and UI updates reject conflicting key aliases, category numbers and mapping prefixes.
- Headers separate tabs, scope and column headings with `ui.layout.header_gap = 1`. Set it to `0` for a dense header.
- `HangarColumnHeader`, `HangarContext` and `HangarSeparator` provide independent, theme-linked highlight customization.

### Fixed

- Parser activity includes parsed injected languages, such as LuaDoc in Lua, and counts each buffer once.
- Floating details retain reliable focus across help, UI updates and refreshes. Custom focus and close bindings update in both panes.

## [0.4.2] - 2026-11-05

### Fixed

- The first install of a Mason package refreshes the Mason registry, so it no longer fails with `mason package not found` before Mason has a registry.
- A Mason package directory without a receipt shows `Broken install`, and install replaces it. A failed Windows uninstall leaves this state.
- An installed LSP server attaches to open buffers without a reopen.
- An enabled LSP server without an executable shows `Missing executable`, not `Idle`.
- The parser tab opens without an error and shows Tree-sitter highlighting per language.
- `try_lint(names)` no longer runs a linter that Hangar disables.

## [0.4.1] - 2026-11-05

### Fixed

- `Hangar.Registry` declares its `package` field for LuaLS. A typed registry that sets `package` no longer reports `inject-field`.

## [0.4.0] - 2026-11-04

### Removed

- **Breaking:** `adapters.dap` and `adapters.activation` are removed. `setup()` rejects both. The built-in integrations replace them.

### Added

- Built-in integrations gate LSP, DAP, conform, nvim-lint and Tree-sitter from saved state. Each one has an `integrations.<name>` switch, default `true`.
- `setup()` accepts no options. The registry is optional and typed as `Hangar.Registry`. Setup rejects an unknown key, field or value with an error that names its path.
- The view lists tools that the backends report, and it merges them with registry entries.
- Parsers can be toggled. A disabled parser stops Tree-sitter for its language.

### Changed

- Install hangar with `lazy = false`, so that the integrations gate each backend from startup.

## [0.3.1] - 2026-10-29

### Fixed

- The details pane renders multiline linter logs and diagnostics, such as Node errors from a failed ESLint configuration load, as separate lines. It no longer raises `'replacement string' item contains newlines` when the linter category refreshes. CRLF output is accepted.

## [0.3.0] - 2026-10-28

### Removed

- **Breaking:** `setup()` no longer accepts `legacy_state_path`, and hangar no longer reads a legacy state file. hangar reads and writes only the file that `state_path` returns. The removed code is archived at `archive/legacy-state-fallback`.

## [0.2.0] - 2026-10-28

### Added

- Formatters and linters work with only a registry. Without `adapters.activation`, hangar uses the table that `filter` received, or the backend lists captured at first use.
- `require("hangar").filter(category, by_ft)` applies saved enablement and order to conform's `formatters_by_ft` or nvim-lint's `linters_by_ft`, so intent persists across restarts.
- `require("hangar").update_ui(values)` replaces the view options from the defaults. An open view rebinds its keys and updates help and footer hints.
- `:help hangar`, generated from the annotations.

### Changed

- Without a saved order, the activation order is the default priority, so a re-enabled tool returns to its position.
- List rewrites keep conform option keys such as `stop_after_first`. Function entries and the `*` and `_` keys stay unchanged.
- `setup` rejects an empty or unknown `ui.categories` list.

## [0.1.0] - 2026-10-28

### Added

- First release: the Tool Manager extracted from OrbitVim as hangar.nvim.
- One view for language servers, debug adapters, formatters, linters, Tree-sitter parsers and Mason packages.
- Options injected through `require("hangar").setup(opts)`; only `registry` is required.
- Formatter and linter changes require `adapters.activation`.
