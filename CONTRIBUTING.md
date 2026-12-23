# Contributing

Thanks for your interest in contributing. This guide explains how the plugin is structured, the rules the code follows, and how to get a change merged.

## Requirements

- Neovim **0.12** or newer
- Tree-sitter parsers for `markdown` and `markdown_inline`
- [lua-language-server](https://github.com/LuaLS/lua-language-server) for type checking
- [StyLua](https://github.com/JohnnyMorganz/StyLua) for formatting
- Optional, for the figure font renderers: `toilet` and `figlet`

## Development workflow

To load your checkout in Neovim with [lazy.nvim](https://github.com/folke/lazy.nvim), point `dir` at it:

```lua
return {
  dir = '~/scaled_markdown.nvim',
  ft = 'markdown',
  opts = {},
}
```

Then use the `make` targets:

```sh
make check
make test
make format
```

| Target              | What it does                                                         |
| ------------------- | -------------------------------------------------------------------- |
| `make check`        | Runs `lint` (LuaLS at `Information` level) and `format-check`        |
| `make lint`         | Type checks with lua-language-server                                 |
| `make test`         | Runs every spec in a clean headless Neovim, one process per spec     |
| `make format`       | Formats `lua/` and `tests/` with StyLua                              |
| `make` / `make all` | `check` followed by `test`                                           |

To run only some specs, call the runner directly with one or more path filters:

```sh
sh tests/run.sh mods/heading core/render
```

A pull request is only reviewed when `make` passes. Passing checks are not enough on their own: open a real markdown buffer (for example `tests/fixtures/all_components.md`) in Neovim with the plugin loaded and confirm the change renders as expected.

## Architecture: microkernel

The plugin follows a **microkernel** architecture. A small, stable kernel owns the lifecycle and every shared service; each markdown element is a plug-in (a **mod**) that the kernel discovers through a single contract.

```
lua/scaled_markdown/
├── init.lua        public API and the list of installed mods
├── health.lua      :checkhealth entry point
├── core/           the kernel
└── mods/           the plug-ins, one folder per markdown element
```

### The kernel (`core/`)

The kernel never knows which mods exist. It only knows the `ModProps` contract.

| Area                                   | Responsibility                                                        |
| -------------------------------------- | --------------------------------------------------------------------- |
| `setup/`                               | Boot sequence: version check, mod registration, config, highlights    |
| `registry/`                            | Validates and registers mods, parses their queries, collects defaults |
| `config/`                              | Merges user config with the defaults collected from every mod         |
| `buffer/`, `autocmd/`                  | Attaching to buffers and scheduling renders                           |
| `parser/`                              | Iterates tree-sitter captures and builds `CaptureDto`                 |
| `render/`                              | Render pipeline, extmark writer, conceal, reveal, viewport            |
| `highlight/`                           | Color math, gradients, theme-aware highlight groups                   |
| `text_art/`                            | Scaled text: the renderers, caching and async rendering               |
| `font/`                                | TrueType/CFF parsing, font discovery and matching, in pure Lua        |
| `raster/`                              | Outline flattening and coverage rasterization                         |
| `symbolize/`                           | Fitting a bitmap to Unicode symbols                                   |
| `terminal/`                            | Terminal capabilities, cell size, Kitty graphics, sixel, tmux passthrough |
| `image/`                               | Pictures: finding the file, converting it, sizing it to the windows   |
| `link/`                                | Following links: the link under the cursor, anchors, opening targets  |
| `cache/`, `file/`, `collection/`       | Recency tracking for caches, reading files, list and map helpers      |
| `html/`                                | HTML tag parsing, element pairing and rendering                       |
| `border/`, `layout/`, `text/`          | Shared building blocks used by more than one mod                      |
| `enums/`, `types/`, `dtos/`            | Shared enums, LuaCATS data structures and DTOs                        |

### The plug-ins (`mods/`)

Each mod exports a `ModProps` table from its `init.lua`:

```lua
---@class ModProps
---@field name string
---@field language LanguageEnum
---@field query string
---@field default_config ModConfigProps
---@field config_schema? ModConfigSchemaProps
---@field highlights? HighlightDefinitionsProps|(fun(mod_config: ModConfigProps): HighlightDefinitionsProps)
---@field render fun(capture_dto: CaptureDto, context_dto: RenderContextDto<ModConfigProps>)
---@field release? fun(buf: integer)
---@field decorate_line_prefix? fun(row: integer, prefix_col: integer, context_dto: RenderContextDto<ModConfigProps>): [string, string][]?
---@field read_inline_spans? fun(text: string, context_dto: RenderContextDto<ModConfigProps>): InlineSpanProps[]
---@field read_inline_styles? fun(text: string, context_dto: RenderContextDto<ModConfigProps>): InlineStyleProps[]
---@field render_fenced_block? fun(fenced_block_dto: FencedBlockDto, context_dto: RenderContextDto<ModConfigProps>): boolean
---@field finish_render? fun(context_dto: RenderContextDto<ModConfigProps>, entries: ExtmarkBatchEntryProps[], start_row: integer, end_row: integer)
---@field check_health? fun(mod_config: ModConfigProps)
```

The kernel registers the mod, runs its tree-sitter `query` against the buffer, and calls `render` once per capture with a `RenderContextDto` that carries the buffer, window, extmark writer, text area width and the mod's own resolved config (`mod_config`). The user configures a mod under a key equal to its `name`, and `enabled = false` turns it off. A mod that keeps state per buffer drops it in `release`, which the kernel calls when the buffer is detached or its rendering is cleared. `finish_render` runs once per render after every mod drew its captures, with the extmarks written so far. A `config_schema` can `migrate` legacy keys (it receives the mod's user config and the whole user config) and `validate` the resolved config.

### Plug-in rules

1. **Self-contained.** Removing a mod means deleting its folder and its `require` line in `init.lua`. Nothing else may break.
2. **No cross-mod coupling.** A mod never requires another mod. Logic needed by two or more mods moves into `core/`.
3. **Mods depend on the kernel, never the other way around.** `core/` must not require anything from `mods/`.
4. **Mirrored file names.** The same file name means the same responsibility in every mod:

| File                 | Responsibility                                                |
| -------------------- | ------------------------------------------------------------- |
| `init.lua`           | Builds and returns the `ModProps` table                       |
| `query.lua`          | The tree-sitter query string                                  |
| `render.lua`         | Renders one capture                                           |
| `default_config.lua` | The mod's default configuration                               |
| `config_props.lua`   | LuaCATS class for the config, extending `ModConfigProps`      |
| `highlight.lua`      | Highlight group definitions, when the mod has its own groups  |
| `enums/`             | The mod's enums; `enums/capture_enum.lua` names the captures  |
| `dtos/`              | The mod's DTOs, named `*_dto.lua` with classes ending in `Dto` |
| `dto_builder.lua`    | Turns raw captures into the mod's DTOs, when needed           |
| `inline_spans.lua`   | Reads the mod's inline spans for other mods (`read_inline_spans`) |
| `inline_styles.lua`  | Reads the highlights the mod gives a text, for other mods (`read_inline_styles`) |
| `health.lua`         | The mod's `:checkhealth` report (`check_health`)              |
| `config_schema.lua`  | Cascade axes, legacy migration and validation of the config   |
| `legacy_config.lua`  | Migrates old config keys to the cascaded shape                |

5. **Small files.** Split by responsibility instead of growing a file.

### Adding a mod

Use `mods/thematic_break/` as the minimal reference.

1. Create `lua/scaled_markdown/mods/<name>/` with at least `init.lua`, `query.lua`, `render.lua`, `default_config.lua` and `config_props.lua`.
2. Declare `<Name>ConfigProps: ModConfigProps` in `config_props.lua`.
3. Return a `ModProps` table from `init.lua` with `name = '<name>'` and the right `LANGUAGE_ENUM` value.
4. Add `require 'scaled_markdown.mods.<name>'` to `MOD_PROPS_LIST` in `lua/scaled_markdown/init.lua`. The order of that list is the render order.
5. Add specs under `tests/specs/mods/<name>/` and, when relevant, an example to `tests/fixtures/all_components.md`.
6. Document the mod: its options in `README.md`, and how it behaves in `docs/`.

If the mod needs something the kernel does not offer yet, add it to `core/` as a generic service in its own pull request or commit, then use it from the mod.

## Code style

- **No comments in code.** Code must explain itself through names and structure. The only exception is LuaCATS annotations (`---@class`, `---@param`, `---@return`, `---@type`, `---@field`, `---@alias`, `---@meta`). Explanations belong in the pull request description and commit messages.
- **Formatting** follows `stylua.toml`: 2 spaces, 80 columns, single quotes, no call parentheses for single string or table arguments.
- **Types.** Plain Lua with LuaCATS. `make lint` must report zero diagnostics.
- **Naming:**
  - Data structures end with `Props` (`HeadingConfigProps`).
  - Enums end with `Enum` and live in `enums/`, in `core/` and inside each mod.
  - DTOs end with `Dto`, live in `dtos/` (`CaptureDto`), and variables holding them end with `_dto`.
  - Constants are `UPPER_SNAKE_CASE`.
  - File and folder names use `snake_case` with `_`, never `-`.
  - Names must be self-explanatory; avoid abbreviations.
- **Declarations at the top.** All file-level `local` declarations (requires, constants, state) go at the top of the file, never in the middle and never as forward declarations.
- **No duplication.** Before writing a helper, search `core/` for one that already does it. If two places need the same logic, extract it into `core/`.
- **No dead code.** Delete superseded files and functions in the same change that replaces them.
- **English only** for names, messages, docs and commits.

## Tests

- Specs live in `tests/specs/`, mirroring the source tree: `core/<area>/<file>_spec.lua` and `mods/<name>/<file>_spec.lua`. End-to-end scenarios go in `tests/specs/integration/`.
- Use the in-repo harness (`harness.spec`, `harness.assertions`) and helpers (`helpers.plugin_session`, `helpers.extmark_reader`, ...). Do not add external test frameworks.
- Every bug fix comes with a spec that fails without the fix.
- Every new mod or kernel service comes with specs covering its behavior.
- Do not change existing specs to make a change pass. If a spec is wrong, fix it in a separate `test:` commit and explain why in the pull request.

## Commits: Conventional Commits

Every commit follows [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/):

```
<type>(<scope>): <description>
```

### Types

| Type       | Use for                                                    |
| ---------- | ---------------------------------------------------------- |
| `feat`     | A new feature or option                                    |
| `fix`      | A bug fix                                                  |
| `perf`     | A change that improves performance without changing behavior |
| `refactor` | A change that neither fixes a bug nor adds a feature       |
| `test`     | Adding or correcting specs                                 |
| `docs`     | README, CONTRIBUTING or other documentation                |
| `style`    | Formatting only, no code change                            |
| `build`    | Makefile, tooling or project configuration                 |
| `ci`       | Continuous integration                                     |
| `chore`    | Maintenance that fits none of the above                    |
| `revert`   | Reverting a previous commit                                |

### Scopes

The scope is the mod name or the kernel area touched:

- Mods: `heading`, `text`, `inline_code`, `latex`, `link`, `link_reference`, `image`, `list`, `checkbox`, `quote`, `code_block`, `table`, `thematic_break`, `html_tag`, `html_block`
- Kernel: `core`, or a specific area such as `render`, `registry`, `config`, `font`, `raster`, `symbolize`, `text_art`, `terminal`, `highlight`, `health`
- Other: `readme`, `tests`, `deps`

Omit the scope only when a change spans the whole project.

### Rules

- Description in the imperative mood, lowercase, no trailing period, at most 72 characters: `fix(table): keep alignment with wide characters`.
- One logical change per commit. A kernel service and the mod that uses it may be separate commits.
- The body explains **why**, not what; wrap it at 72 columns.
- Breaking changes (renamed options, removed mods, changed public API) use `!` after the scope and a `BREAKING CHANGE:` footer:

```
feat(config)!: rename heading.sizes to heading.scale

BREAKING CHANGE: `heading.sizes` is now `heading.scale`.
```

- Reference issues in the footer: `Closes #12`.

### Examples

```
feat(quote): add warning callout icon
fix(render): resolve viewport range without nvim_win_call
perf(symbolize): cache glyph cell matches per font size
refactor(core): move border charset out of the table mod
test(link): cover reference-style links
docs(readme): document the sixel renderer
```

## Pull requests

1. Fork the repository and create a branch named after the change: `feat/heading-underline`, `fix/table-wide-chars`.
2. Keep the pull request focused on one change.
3. Make sure `make` passes and that you checked the result in a real Neovim session.
4. Title the pull request with a Conventional Commit header; it becomes the squash commit message.
5. In the description, explain the motivation, what changed, and how you verified it. Add screenshots for visual changes, and the terminal used (Kitty, WezTerm, Ghostty, tmux, ...) for anything involving graphics.
6. Update the documentation in the same pull request, each kind in its own place:

| Change                                             | Where                                 |
| -------------------------------------------------- | ------------------------------------- |
| Options, commands, keys, requirements and warnings | `README.md`                           |
| How a feature behaves beyond its options           | The page of the feature in `docs/`    |
| Architecture, tooling and conventions              | `CONTRIBUTING.md`                     |

## Reporting issues

Include:

- Neovim version (`nvim --version`)
- Terminal and multiplexer, with versions
- Operating system
- The output of `:checkhealth scaled_markdown`
- A minimal markdown snippet and config that reproduce the problem
- What you expected and what happened, with a screenshot when visual

## License

scaled_markdown.nvim is dual-licensed under the [GPL-3.0](LICENSE) and the [MIT License](LICENSE-MIT). By contributing, you agree that your contributions are licensed under both, so the project can keep offering the two licenses.
