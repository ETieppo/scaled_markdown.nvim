# Mods

How the keys of the mods combine, and what each element does with them. The keys themselves are listed in the [README](../README.md#mods).

## How keys cascade

Mods with variants (heading levels, list levels, checkbox states, link kinds, callouts, code languages and HTML elements) take the same keys at every level: a key at the top of the mod applies to every variant, and the same key inside a variant overrides it for that variant only. Each variant also takes `enabled = false` to leave it untouched.

Your values always win over the built-in ones, so `list = { icon = '-' }` changes every level even though each level has its own default bullet.

## Colors

Every mod, and every variant inside it, takes `fg` (text color) and `bg` (background color). Each is one hex color, or a list of them for a gradient where the mod draws one (heading, inline code, quote bars, code block borders, thematic breaks and table borders); elsewhere the first color is used.

They are applied on top of the mod's own highlight groups, so whatever they leave unset keeps following your colorscheme: `list = { fg = '#89b4fa', l2 = { fg = '#cba6f7' } }`, `inline_code = { fg = '#f38ba8', bg = { '#313244', '#45475a' } }`, `quote = { fg = { '#89b4fa', '#cba6f7' } }`.

Inline code without a `bg` takes its colorscheme's code background, or a shade between the `Normal` background and foreground when the colorscheme has none; its `padding` text is drawn on both sides of the code inside that background, and `padding = ''` removes it.

## Width

Everything sized to the window uses the top-level `max_width` instead when the window is wider: tables wrap their cells at it, and headings, code blocks, thematic breaks, centered math and pictures fit inside it. When it is not set, the full text width of the window is used.

`heading`, `code_block`, `table`, `thematic_break`, `latex`, `image`, `html_tag` and `html_block`, and every variant inside them, take `max_width`. It replaces the top-level `max_width` for that mod or variant, so it can be narrower or wider; a variant without one uses its mod's, and a mod without one uses the top level. The window still wins when it is narrower. In a 160-column window, `max_width = 80, mods = { table = { max_width = 120 }, heading = { h1 = { max_width = 60 } } }` renders `h1` at 60 columns, tables at 120 and everything else at 80. An `<img>` takes the `max_width` of the mod that renders it: `html_tag` inside a paragraph, `html_block` inside an HTML block.

## Full example

This touches every mod; not every value in it is the default.

```lua
mods = {
  heading = {
    style = 'pill',
    link_color = false,
    fg = { '#89b4fa', '#cba6f7' },
    icon_gap = ' ',
    icon_position = 'middle',
    graphics = { font = 'FreeSans:bold' },
    typeface = { font = 'FreeSans:bold' },
    h1 = { plain = { icon = '󰉫' }, graphics = { line_height = 3 }, typeface = { rows = 7 }, toilet = { font = 'mono12' }, figlet = { font = 'big' } },
    h2 = { plain = { icon = '󰉬' }, graphics = { line_height = 2 }, typeface = { rows = 5 }, toilet = { font = 'mono9' }, figlet = { font = 'standard' } },
    h3 = { plain = { icon = '󰉭' }, graphics = { line_height = 1.5 }, typeface = { rows = 4 }, toilet = { font = 'smblock' }, figlet = { font = 'small' } },
    h4 = { plain = { icon = '󰉮' } },
    h5 = { plain = { icon = '󰉯' }, style = 'accent' },
    h6 = { plain = { icon = '󰉰' }, style = 'muted', fg = '#a6adc8' },
  },
  list = { l1 = { icon = '●' }, l2 = { icon = '○' }, l3 = { icon = '◆' }, l4 = { icon = '◇' } },
  checkbox = { unchecked = { icon = '☐' }, checked = { icon = '■' } },
  quote = {
    bar = '▌',
    NOTE = { icon = '󰋽 ', title = 'Note', color = 'DiagnosticInfo' },
    STAR = { icon = '★ ', title = 'Star', color = 'Special' },
  },
  code_block = {
    min_width = 40,
    horizontal_padding = 1,
    keys = { pan_left = 'zh', pan_right = 'zl' },
    diagram = { command = 'mmdc' },
    languages = {
      lua = { icon = ' ' },
      python = { icon = ' ', min_width = 60 },
      unknown = { icon = ' ' },
    },
  },
  table = {
    cell_padding = 1,
    min_column_width = 3,
    fg = { '#89b4fa', '#cba6f7' },
    row_underline = { enabled = false, fg = { '#45475a', '#585b70' } },
    row_stripes = { enabled = false, bg = '#1e1e2e', fg = '#cdd6f4' },
  },
  link = { icon = '🔗', autolink = { icon = '⌁ ' } },
  link_reference = { icon = '¶ ' },
  image = { icon = '󰋫 ' },
  inline_code = { delimiter_replacement = ' ', padding = ' ' },
  latex = {
    renderer = 'auto',
    command = 'ratex-render',
    baseline = 0.25,
    center_display_math = false,
    highlight_symbols = true,
    command_symbols = { R = 'ℝ' },
  },
  text = { conceal_delimiters = true },
  thematic_break = { character = '─' },
  html_tag = {
    elements = {
      kbd = { highlight = 'ScaledMarkdownHtmlKeyboard', padding = ' ' },
      a = { icon = '🔗' },
      img = { icon = '󰋫 ' },
      video = { icon = '󰕧 ' },
    },
    conceal_comments = false,
  },
  html_block = { conceal_comments = true },
}
```

## Headings

A key at the top applies to every level, and the same key inside `hN` overrides it for that level only, so `{ icon = '#', h6 = { typeface = { rows = 3 } } }` gives `h6` the shared icon and its own size.

`icon`, `fg` and `bg` outside a renderer table apply to every renderer of that level, while a renderer's own `icon`, `fg` or `bg` only apply when that renderer draws the heading; `plain` is used whenever a heading is drawn at text size (with the `plain` renderer, or when the active renderer has no size for that level).

By default only `plain` has icons (`󰉫`…`󰉰`), so scaled headings show none; `icon = ''` hides one.

A level is scaled when the renderer has what it needs (a font, plus `rows` or `line_height`). Without `fg`, headings use `gradient.colors`.

A heading drops its markdown syntax, so `### Built with [Neovim](https://neovim.io)` reads "Built with Neovim".

HTML and images are reduced to text too: tags and comments are removed, `<br>` becomes a space, entities such as `&amp;` become their character, and an image that is not drawn shows its alt text, so `# Press <kbd>K</kbd> ![now](now.svg)` reads "Press K now". An `<img>` without one shows its title or file name.

The source of a heading can be longer than the window, for example with a long link: its text is concealed, so only the heading shows. It stays visible below the first row with `conceallevel=0`, and on the cursor line with `reveal.cursor_line = false`.

With the `graphics` renderer, an image small enough for the line is drawn in it, as on GitHub, and a larger one below the heading; see [Images in headings](pictures.md#images-in-headings).

With `link_color = true` (off by default), the text of a link is drawn in the link color, as GitHub does, and the rest of the heading keeps its gradient.

The color is `ScaledMarkdownHeadingLink`, which takes the colorscheme's link color (`@markup.link.label`, then `@markup.link`, then `Identifier`) and can be overridden with `vim.api.nvim_set_hl`.

It applies to the `graphics` renderer and to the `accent` and `muted` styles. A pill keeps its colors, since link text on the gradient fill would be hard to read, and the `typeface`, `toilet` and `figlet` renderers draw a heading in one gradient.

### Characters used by `typeface`

`symbols` lists the character classes `typeface` may draw with: `solid`, `half` (or `hhalf`/`vhalf`), `quad`, `block`, `sextant`, `octant`, `braille`, `eighth` and `wedge`. A `-` prefix removes a class. More classes give finer shapes, but only if the terminal can draw them:

- `solid`, `half`, `quad` and `eighth` come from the Block Elements range, which almost every monospace font has, including Menlo and SF Mono on macOS
- `sextant`, `octant` and `wedge` come from newer Unicode ranges. Terminals such as foot, Kitty, WezTerm and Ghostty draw them on their own, but others depend on the font and may show gaps or fallback glyphs
- `wedge` adds diagonal edges. It smooths slanted strokes but can leave small spikes, so it is not on by default

When `symbols` is not set, the plugin picks `octant+solid+half+quad+eighth`, `sextant+solid+half+quad+eighth` in iTerm2, which draws sextants but not octants on its own, or `solid+half+quad+eighth` in macOS Terminal, which draws these characters from the font. If headings show broken or missing pieces in another terminal, set `symbols = 'solid+half+quad+eighth'`. Gaps between rows usually mean the terminal's line spacing is above 1.0.

## Quotes and callouts

`quote` takes `bar`, `icon`, `title`, `color` and `enabled`, at the top for every quote and inside an upper-case key for one `[!TYPE]` callout (the marker is case-insensitive). `color` is the highlight group used for the title and the bar; plain quotes without it use the gradient.

GitHub callouts (`NOTE`, `TIP`, `IMPORTANT`, `WARN`, `WARNING`, `CAUTION`) and Obsidian callouts (`ABSTRACT`, `SUMMARY`, `TLDR`, `INFO`, `TODO`, `HINT`, `SUCCESS`, `CHECK`, `DONE`, `QUESTION`, `HELP`, `FAQ`, `ATTENTION`, `FAILURE`, `FAIL`, `MISSING`, `DANGER`, `ERROR`, `BUG`, `EXAMPLE`, `QUOTE`, `CITE`) come built in. Override any field, or add new types with upper-case letter-only keys such as `STAR`.

## Code blocks

`code_block` shows the language's icon before its name in the top border. `icon`, `min_width`, `horizontal_padding`, `keys`, `diagram` and `enabled` apply to every block at the top and to one language inside `languages.<name>` (case-insensitive, aliases like `py` or `sh` included). `languages` is merged with the built-in Nerd Font table, so you only list what you want to change. Languages without an entry use `languages.unknown`. Icons need a Nerd Font.

A code block keeps its box at the text width (or `max_width`). When a line is wider than the box, the block shows the part that fits and every line is cut at the same columns, as on GitHub, where the block scrolls sideways. On any line of the block, `zh` and `zl`, Vim's own keys for scrolling sideways, move all of its lines together by eight columns, or by a count of them (`3zl`), and stop at the widest line's end; `h` and `l` move the cursor as usual. The keys are `mods.code_block.keys = { pan_left = 'zh', pan_right = 'zl' }`, separate from the `images.keys` that move a wide formula or diagram, and `false` turns one off. The syntax colors stay, and a tab is drawn as the spaces it takes. A block that fits its box is drawn as before. A revealed line (`reveal.cursor_line`) shows its whole source.

## Lists, checkboxes and links

`list` takes `icon` and `enabled` at the top and inside `l1`…`l4`; deeper lists cycle through the levels, and adding `l5` and beyond extends the cycle. `checkbox` takes them at the top and inside `checked` and `unchecked`, and `link` at the top (labeled links) and inside `autolink`.

## Tables

Bold, italic, struck-through text and links in a cell are drawn without their markup, in the colors of the `text` and `link` mods, and the columns are sized to the text shown. A link in a cell has no icon.

`table` takes `fg` for its borders and cell text (one hex color or a list for a gradient along the borders; `gradient.colors` when not set) and `bg` for its background, and can separate body rows without adding lines: `row_underline` draws a thin colored underline at the bottom of every body row but the last, and `row_stripes` gives every second body row a slightly lighter background.

Both are off by default and take `fg` and `bg`, each one hex color or a list of them for a gradient across the row: in `row_underline`, `fg` is the color of the underline and `bg` the background of the underlined line; in `row_stripes`, `bg` is the stripe and `fg` the text on it.

Without colors, they blend the `Normal` background toward its text color (an underline color needs a terminal that supports colored underlines, such as Kitty, iTerm2 or WezTerm), and `ScaledMarkdownTableRowUnderline` and `ScaledMarkdownTableRowStripe` can also be overridden with `vim.api.nvim_set_hl`.

## HTML

`html_tag` renders HTML inside paragraphs (`<kbd>Ctrl</kbd>`, `<b>…</b>`, `<br>`) and `html_block` renders HTML blocks (`<div align="center">…</div>`, `<details>`).

Both hide the tag markup and style the content by element: `b`, `strong`, `summary` and `h1`–`h6` are bold, `i`, `em`, `cite`, `var` and `dfn` italic, `u` and `ins` underlined, `s`, `del` and `strike` struck through, `mark` highlighted, `kbd` drawn as a padded key, `code`, `samp` and `tt` as code, `sub` and `sup` with `ScaledMarkdownHtmlScript`, `small` dimmed and `a` as a link with its icon.

`img` and `video` become their icon followed by the `alt` text, `title` or file name, void elements such as `br` and `hr` are hidden, and comments are dimmed unless `conceal_comments` is set. Other elements (`div`, `span`, `p`, …) only lose their tags.

`elements` maps a lower-case tag name to `{ highlight, padding, icon, enabled }`, is merged with the built-in table, and lets you style any tag; the same keys at the top apply to every element. Tags inside code spans stay untouched, and no HTML parser is needed.

## Keys of earlier versions

The flat keys of earlier versions (`bullets`, `checked_icon`, `autolink_icon`, `callouts`, `language_icons`, `link_icon`, `icons_by_level`, …) still work and are converted to the cascaded shape.

The `colors` key of earlier versions still works: it becomes `fg`, except in `table.row_stripes`, where it becomes `bg`.
