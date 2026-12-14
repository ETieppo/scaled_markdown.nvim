# scaled_markdown.nvim

Markdown rendering for Neovim with **scaled headings**.

Most markdown plugins can only change colors and add icons, because a terminal cell is always the same size. `scaled_markdown.nvim` gets around this by drawing headings as large text, either as real images through the Kitty graphics protocol or as Unicode block-character art. Everything else in the document (lists, quotes, tables, code blocks, links and more) is rendered in place with extmarks and conceal.

## Features

- **Scaled headings** with a per-level size, a theme-aware color gradient, icons and pill-shaped line styles
- **Five renderers**, with automatic fallback when one is not available
- **Pure Lua font engine** that reads TrueType and CFF/OpenType fonts, rasterizes glyphs and maps them to Unicode symbols, with no `magick`, `chafa` or `fc-match` needed
- **Full set of markdown elements**: text emphasis, inline code, links, link references, images, lists, checkboxes, block quotes with GitHub callouts, code blocks, tables, thematic breaks, LaTeX math and inline and block HTML tags
- **Reveal on cursor**: the raw markdown comes back on the cursor line and in visual selections
- **Viewport rendering** with debounced updates, so large files stay fast
- **Modular design**: each markdown element is its own mod and can be configured or turned off on its own
- **`:checkhealth` support** for parsers, renderers, terminal capabilities and pictures

#### Headings

<img src="./assets/headings.png">

#### Code blocks

<img src="./assets/code_block.png">

#### Tables

<img src="./assets/tables.png">

#### Pictures and video

<img src="./assets/pictures.png">

An animated GIF or a local video plays in place, and `<CR>` plays and pauses it:

<img src="./assets/pictures_video.gif">

#### Callouts

<img src="./assets/callouts.png">

#### LaTeX

<img src="./assets/latex.png">

With [RaTeX](https://github.com/erweixin/RaTeX) on a sixel terminal, math is typeset as pictures:

<img src="./assets/latex_pictures.png">

A formula wider than the text moves with `h` and `l`, and `-` shrinks it to fit. `f` shows it full screen, where `+` and `-` zoom:

<img src="./assets/latex_wide.gif">

#### Mermaid

<img src="./assets/mermaid.png">

A diagram taller than the window comes in slices, and `j` and `k` move through it a row at a time:

<img src="./assets/mermaid_tall.gif">

#### Don't you like the colors?

No worries! you can customize so many items

<img src="./assets/colors.png">


## Requirements

- Neovim **0.12+**
- Tree-sitter parsers `markdown` and `markdown_inline`
- A Nerd Font for the default heading icons (optional)
- ImageMagick, to draw pictures on sixel terminals (optional)
- ffmpeg, to show and play videos (optional)
- mermaid-cli (`mmdc`), to draw Mermaid diagrams (optional, see [Diagrams](#diagrams))

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
return {
  'etieppo/scaled_markdown.nvim',
  ft = 'markdown',
  opts = {},
}
```

For a local checkout:

```lua
return {
  dir = '~/scaled_markdown.nvim',
  ft = 'markdown',
  opts = {},
}
```

Without a plugin manager, call `require('scaled_markdown').setup({})`.

## Configuration

These are the defaults. You only need to pass the keys you want to change.

```lua
require('scaled_markdown').setup({
  enabled = true,
  file_types = { 'markdown' },
  renderer = 'graphics',
  reveal = {
    cursor_line = true,
    visual_selection = true,
  },
  window_options = {
    conceallevel = 2,
    concealcursor = '',
  },
  gradient = {
    steps = 16,
  },
  terminal = {
    fallback_cell_width_pixels = 10,
    fallback_cell_height_pixels = 22,
    allow_tmux_passthrough = true,
    graphics_protocol = 'auto',
  },
  images = {
    enabled = true,
    command = 'magick',
    animate = true,
    ffmpeg = 'ffmpeg',
    video_frame_rate = 12,
    smooth_scroll = true,
    keys = {
      play = '<CR>',
      open = '<CR>',
      fullscreen = 'f',
      pan_left = 'h',
      pan_right = 'l',
      zoom_in = '+',
      zoom_out = '-',
    },
  },
  links = {
    keys = {
      follow = '<CR>',
    },
  },
  mods = {},
})
```

Optional keys:

- `max_width`: the widest the rendering gets, in columns. Everything sized to the window uses it instead when the window is wider: tables wrap their cells at it, and headings, code blocks, thematic breaks, centered math and pictures fit inside it. When it is not set, the window's full text width is used. It is a default: those mods and their variants can set their own (see [Mods](#mods)).
- `gradient.colors`: one hex color or a list of them, such as `{ '#89b4fa', '#cba6f7' }`. When it is not set, the colors come from your colorscheme.
- `gradient.fill_foreground`: text color for headings drawn on a gradient fill.
- `terminal.cell_width_pixels` / `terminal.cell_height_pixels`: set the cell size by hand when it cannot be measured.
- `terminal.graphics_protocol`: `auto`, `kitty_placeholder`, `sixel` or `none`.
- `terminal.allow_tmux_passthrough`: lets the plugin turn on `allow-passthrough` for its own tmux pane. With `false`, graphics inside tmux need you to set it yourself.
- `images.enabled` / `images.command` / `images.keys`: draw pictures; see [Pictures](#pictures).
- `images.animate` / `images.ffmpeg`: play animated GIFs and videos; see [Pictures](#pictures).
- `images.video_frame_rate`: how many frames of a video play each second, from 1 to 50; see [Pictures](#pictures).
- `images.smooth_scroll`: scroll past pictures a row at a time; see [Pictures](#pictures).
- `links.keys.follow`: the key that follows the link under the cursor; see [Links](#links).

## Renderers

| Renderer   | How it draws headings                                               | Requirements                                              |
| ---------- | ------------------------------------------------------------------- | --------------------------------------------------------- |
| `graphics` | Real anti-aliased images (Kitty placeholders or sixel)              | A supported terminal (see below) and `termguicolors`      |
| `typeface` | Glyphs rasterized from a system font into octant/block characters   | An installed TrueType/OpenType font                       |
| `toilet`   | Text art from `toilet` fonts                                        | The `toilet` binary                                       |
| `figlet`   | Text art from `figlet` fonts                                        | The `figlet` binary                                       |
| `plain`    | No scaling, only styling                                            | Nothing                                                   |

If the configured renderer is not available, the plugin tries the others in this order: `graphics` → `typeface` → `toilet` → `figlet`.

### Terminal support for `graphics`

The plugin asks the terminal what it supports (XTVERSION and primary device attributes) and picks a protocol on its own:

| Protocol            | Terminals                                                                      | Notes |
| ------------------- | ------------------------------------------------------------------------------ | ----- |
| `kitty_placeholder` | Kitty 0.28+, Ghostty                                                           | Images live in the text, so scrolling and splits stay smooth. Also works inside tmux |
| `sixel`             | WezTerm, foot, Konsole, xterm (`-ti vt340`), Windows Terminal, iTerm2, contour, mlterm | Images are drawn at screen positions after each redraw. Also works inside tmux built with sixel support |

With sixel, keep these limits in mind:

- the screen briefly redraws when headings move, for example while scrolling
- a heading is not drawn while it is partly off screen, under a floating window or the completion menu, or on the last screen rows
- the image edges are blended with the `Normal` background color, or with the terminal background when `Normal` has none
- iTerm2 paints the cells under an image with its own profile background, so the plugin uses that color there; headings only blend in when the iTerm2 profile background matches the colorscheme
- inside tmux, sixel needs a tmux built with sixel support (`tmux display -p '#{sixel_support}'` prints `1`) and a client terminal that tmux knows has the `sixel` feature
- xterm needs sixel turned on and enough color registers, for example `xterm -ti vt340 -xrm 'XTerm*numColorRegisters: 256'`

WezTerm draws headings and pictures with sixel and plays videos as JPEG, through the iTerm2 image protocol, because it draws JPEG several times faster. The icon on such a video uses the Kitty graphics protocol. Inside tmux, or with `terminal.graphics_protocol = 'sixel'`, videos play in sixel there too.

If detection gets it wrong, set `terminal.graphics_protocol` to `kitty_placeholder`, `sixel` or `none`. Sixel cannot scale images, so headings only line up with the text when the cell size is right. `:checkhealth scaled_markdown` shows the protocol in use and whether the cell size was measured.

### Pictures

On a sixel terminal, an image that stands alone on its line, `![alt](path)` or `<img src="path">`, is drawn as a picture. The marker of a list item, task or quote may come before it, it may be the text of a link, and it may be all there is in a table cell. Everything else keeps showing its icon and label: images that share a line with text, remote and `data:` URLs (fetching them would reach the network each time a document opens), and any image while it is being converted.

- Pictures are converted by ImageMagick (`images.command`, `magick` by default). PNG, JPEG, GIF (its first frame), WebP, BMP and SVG are drawn, each read only as the format its extension names; other files keep their label. ImageMagick runs with size, disk and time limits, so a file that declares a picture over 128 megapixels fails instead of filling memory. Without ImageMagick, images show their label as before.
- An image for GitHub's other theme (a path ending in `#gh-dark-mode-only` or `#gh-light-mode-only`, compared with `'background'`) hides its line, whether or not pictures are drawn, so a logo shipped in two versions shows once.
- A `<picture>` draws the `<source>` whose `media` is `(prefers-color-scheme: dark)` or `(prefers-color-scheme: light)`, whichever matches `'background'`, and otherwise its `<img>`. `:set background=light` shows the other one.
- Tags around an `<img>` on its line, such as `<p align="center"><img src="path"></p>`, do not count as text: the picture is drawn. One inside `<a>` is drawn without the link icon, and so is `[![alt](path)](url)`.
- In a table, a picture is at most as wide as the table's width divided by its columns, and its row is as tall as its tallest picture.
- A line longer than the window has its text concealed so the picture takes its place; with `conceallevel=0` such a line keeps its label.
- A path is relative to the document; a leading `/` means the repository root, as on GitHub.
- A picture keeps its own size and only shrinks to fit the window, or `max_width` when that is narrower. When several windows show the document, it fits the narrowest and shortest of them, since its size is shared. An `<img width="...">` sets its width at ten CSS pixels per column (GitHub's text column is about 890 pixels, close to 90 columns), or a percentage of the text width; without one, `height="..."` in pixels sets its height at the same scale.
- Inside an element with `align="center"`, such as `<p>`, `<div>` or `<h1>`, pictures, text and headings are centered in the text width (or `max_width`), as on GitHub. Each line of text is centered by itself; lists, quotes, tables and code blocks stay at the left.
- A picture that is partly scrolled off shows the rows still on screen. It is also cut into one strip per cell row for this, which costs about a fifth more memory than the picture alone.
- Like headings, a picture is sent again whenever it moves or Neovim writes over it, so large pictures cost more while scrolling.
- Near a picture, `j`, `k`, `<Down>` and `<Up>` scroll it into and out of view a row at a time, where Neovim would jump by its whole height: the cursor waits on its line until the next one fits. `'scrolloff'` is lowered for the window while a picture leaves no room for it. A count, a macro and a key you have mapped yourself work as usual. `images.smooth_scroll = false` turns it off.
- A picture stays on its line when the cursor is there, whatever `reveal` says, and shows its source in insert and replace mode.
- While the cursor is on a picture, the cursor line band runs down all of its rows beside it, not only the first, so the band shows where the picture's keys work. It needs `'cursorline'` with the line shown (`'cursorlineopt'` other than `number`), and a picture as wide as the window leaves it no room.
- On the line of a picture, `f` shows it full screen, where the same key, `q` or `<Esc>` goes back. The key is mapped only while the cursor is on such a line, so it keeps its meaning everywhere else. `images.keys = { fullscreen = ... }` changes it, and `false` turns it off.
- In full screen a still picture starts fitted to the screen. `+` shows it a quarter larger and `-` a quarter smaller, back down to the fitted size; `h`, `j`, `k` and `l` move around a picture larger than the screen, eight columns or four rows a step, and a count takes several steps (`3+`, `5j`). It grows to four times the fitted size, or to one screen pixel for each of its own when that is more. A size shown for the first time takes a second or more to make, so until it is ready the same part of the size already on screen is shown stretched, which looks blocky for that moment. While a key repeats, the newest view that is ready is shown, and the views around the current one are made ahead. The keys are `images.keys.zoom_in`, `zoom_out`, `pan_left` and `pan_right`; `j` and `k` are fixed. A video keeps the size of the screen.
- A picture that changes on disk is drawn again by itself, and one that does not exist yet is drawn once it does.
- When ImageMagick or ffmpeg fails on a file, for example when the temporary directory is full, a warning names the file and the error, once per file until `:ScaledMarkdown refresh`.
- An animated GIF or WebP plays, as on GitHub. A local `<video src="clip.mp4">` (MP4, M4V, MOV, WebM, MKV or OGV) shows its first frame and a play icon, and plays by itself when it has `autoplay`; `loop` makes it loop. `![alt](clip.mp4)` shows one too. Videos need ffmpeg (`images.ffmpeg`), which reads only local files, as the container the extension names; a video that is not drawn shows the video icon and its file name. A video of any length plays, at `images.video_frame_rate` frames a second (12 by default). On a computer that cannot convert it that fast, it waits for its next frames and then plays at a lower rate. Animated images keep their own speed and play at most 300 frames, as many as fit in 64 MB of sixel. An animated image is read whole while it is converted, so one whose frames add up to more than 48 megapixels (100 frames of 800×600, about 1.1 GB while converting) stays still.
- On the line of a video or an animated image, `<CR>` plays and pauses it, and so does that key or `<Space>` in full screen. Full screen starts from the beginning, and there is no sound. A paused picture keeps a play icon; a pause icon shows for a moment when it starts and when the cursor lands on it. `images.keys = { play = ... }` changes the key, and `false` turns it off.
- On the line of a still picture, `<CR>` opens its file with the system's viewer (`vim.ui.open`). `images.keys = { open = ... }` changes the key, and `false` turns it off. A picture inside a link, such as a badge, follows the link instead, as a click does on GitHub; see [Links](#links).
- A video is converted 12 frames at a time, in the background, a little ahead of where it plays, so a paused video or one off screen soon converts nothing. Its frames are kept up to about 64 MB: a video that fits loops from memory, and a longer one drops frames that have played and converts them again when it loops, which keeps several processor cores busy for as long as it plays. Playing sends one frame at a time, only while the whole picture is on screen, and only once the terminal has read the one before: a terminal that cannot draw them all shows fewer frames a second, at the same speed. A picture that is scrolled partly off, covered by a window or the popup menu, or under the command line or a long message pauses. Frames count toward the same 128 MB as the pictures, so many animations evict older pictures rather than add up; a picture on screen is never evicted for them, and an animated image that does not fit plays the frames that do. A frame of a 600 pixel wide video is 30 to 100 KB of sixel depending on how busy it is: two such videos measured about 830 KB a second, and busy ones can pass 2 MB a second. `images.animate = false` keeps every picture still.

### Diagrams

Where pictures are drawn (see [Pictures](#pictures)), a closed ` ```mermaid ` block shows its diagram instead of its source. [mermaid-cli](https://github.com/mermaid-js/mermaid-cli) draws it. Its settings are the `diagram` key of the `code_block` mod, `mods.code_block.diagram = { enabled = true, command = 'mmdc', puppeteer_config = nil }` by default. Like every `code_block` key it cascades into the languages, and `languages.mermaid.diagram` sets Mermaid alone. Without the command, or with `enabled = false`, the block stays a code block. The old top-level `diagrams.mermaid` key is still accepted. `:checkhealth scaled_markdown` says whether `mmdc` was found.

- mermaid-cli needs Node.js 22.13 or newer and a Chromium-family browser. `npm install -g @mermaid-js/mermaid-cli` installs about 460 MB of packages, and Puppeteer downloads its own Chrome into `~/.cache/puppeteer` unless `PUPPETEER_SKIP_DOWNLOAD` is set. To use a browser you already have, write a Puppeteer config such as `{ "executablePath": "/usr/bin/chromium" }` and set `mods.code_block.diagram.puppeteer_config` to its path.
- A diagram follows the colorscheme, dark or light: its background is the one pictures are blended with (`Normal`'s, or the terminal's), its text is `Normal`'s, node fills are blends of the two, borders take the color of `Function` and lines that of `Comment`. Changing the colorscheme draws the diagrams again; going back finds the pictures drawn before, which are kept in `stdpath('cache')/scaled_markdown/generated/mermaid`, up to 64 MB.
- mermaid-cli draws in a headless browser, and a node label can hold HTML such as `<img src="https://...">`, which that browser fetched even at Mermaid's default `securityLevel`. So that opening a document never reaches the network, the browser resolves no host names: the plugin adds `--host-resolver-rules=MAP * ~NOTFOUND` to the `args` of the Puppeteer config, after any of your own. Images from the web do not show in a diagram. mermaid-cli also runs in the plugin's cache folder, not in the folder of the document, because Puppeteer loads a `.puppeteerrc.cjs` it finds from where it runs upward, and that file is code: one in a project you opened is not read. Name the browser to use with `mods.code_block.diagram.puppeteer_config`.
- A diagram is drawn at its own size, ten CSS pixels to a column, so its text is the size of the text around it. mermaid-cli fits a diagram into a page 800 pixels wide, which shrank the text of a wide flowchart to a third; the plugin turns that off (`useMaxWidth`) for flowcharts and sequence, state, class and entity diagrams. A diagram wider than the text width (or `max_width`) starts fitted to it, so all of it shows. One that would have to shrink below two fifths of its size, where its text stops being readable, keeps its size instead and shows its left part. On its line `+` shows it a quarter larger, up to its own size, and `-` a quarter smaller, down to the fitted size; a count takes several steps (`3+`). Once it is wider than its room, `l` and `h` move it, as they do a wide formula, and `j` and `k` go through its slices. To move around it freely, zoom in full screen (`f`). The size shown stays until the next one is drawn, and the zoom keeps the middle of the view and the cursor on its part of the diagram. `images.keys = { zoom_in = ..., zoom_out = ... }` changes the keys, and `false` turns one off. `max_width` applies to diagrams as to everything else; `mods = { code_block = { max_width = ... } }` gives code blocks and diagrams more room than the text. One that is taller than the window is cut into slices of about 16 rows, one below the other, each on a row of its block: Neovim cannot scroll through a picture taller than its window, and fitting the height would shrink a tall flowchart until it cannot be read. The cursor stops on each slice, and `f` shows the whole diagram on one screen. A block with too few rows for its slices is fitted to the window instead.
- The picture hangs off the last rows of the diagram's source, not off its closing fence: Neovim's Markdown highlighting hides fence lines, and a picture on a hidden line gets no rows of its own and is painted over the text below. The fence after the picture has one cost: once the first row of a diagram has scrolled off the top, `<C-e>` and the mouse wheel take its other rows away in one step. `j`, `k` and scrolling up still move it a row at a time.
- Each run starts the browser, which takes one to two seconds. Diagrams that change within a third of a second of each other are drawn in one run, and a diagram is drawn once: its picture is kept on disk and found again for the same text and colors, in later sessions too. When one diagram in a run does not parse, mermaid-cli draws none of them, so the plugin draws each alone, three at a time.
- A diagram is drawn at twice its size and shown at its own size, so it stays sharp. Resizing the window or changing the font does not draw it again.
- A diagram that cannot be drawn keeps its code block, with an error diagnostic on its opening fence that holds mermaid-cli's message, such as `Parse error on line 2` and the place in the line. It is tried again when its text changes, or after `:ScaledMarkdown refresh`.
- In normal mode the cursor steps over a diagram as over a picture. In insert and replace mode the block shows its source, and the new diagram is drawn once you leave.

### Links

While the cursor is on a link in a rendered buffer, `<CR>` follows it, the way a click does on GitHub. The key is mapped only while the cursor is on a link, so it keeps its meaning everywhere else, and a mapping of your own for it comes back when the cursor leaves.

- `#anchor` jumps to the heading with that anchor, made the way GitHub makes them (`## Getting Started` is `#getting-started`, and a second `## Setup` is `#setup-1`), or to an HTML element with that `id` or `name`. The jump goes into the jump list, so `<C-o>` comes back.
- A path opens that file in Neovim, relative to the document or, with a leading `/`, to the repository root, as on GitHub. `other.md#usage` opens the file and jumps to its heading. A binary file, such as a picture or a PDF, opens with the system's viewer instead.
- An address with a scheme (`https:`, `mailto:`, …) and an autolink open with the system's handler through `vim.ui.open`.
- Reference links (`[text][label]`, `[label][]`, `[label]`) follow their definition.

`links.keys = { follow = ... }` changes the key, and `false` turns it off.

### Inside tmux

The `graphics` renderer also works inside tmux. With sixel terminals, the plugin hands the image to tmux, which keeps it in the pane and redraws it on its own; no tmux option is changed. With Kitty and Ghostty (tmux 3.3 or newer), images are sent straight through the terminal connection, with no temporary files, so they work over SSH too. In that case the plugin:

- reads the outer terminal, its true color support and its cell size from the tmux client
- sets `allow-passthrough` to `all` (or `on` on tmux versions without `all`) on its own pane only, never globally, and puts the old value back when Neovim exits (turn this off with `terminal.allow_tmux_passthrough = false`)

The tmux client needs the `RGB` feature, because the image id travels in the text color. Most setups already have it. If `:checkhealth scaled_markdown` says it is missing, add this to `tmux.conf`:

```tmux
set -as terminal-features ',xterm*:RGB'
```



### Mods

Each element is configured under `mods.<name>`, and any mod can be turned off with `enabled = false`.

Mods with variants (heading levels, list levels, checkbox states, link kinds, callouts, code languages and HTML elements) take the same keys at every level: a key at the top of the mod applies to every variant, and the same key inside a variant overrides it for that variant only. Each variant also takes `enabled = false` to leave it untouched. Your values always win over the built-in ones, so `list = { icon = '-' }` changes every level even though each level has its own default bullet. The flat keys of earlier versions (`bullets`, `checked_icon`, `autolink_icon`, `callouts`, `language_icons`, `link_icon`, `icons_by_level`, …) still work and are converted to this shape.

Every mod, and every variant inside it, also takes `fg` (text color) and `bg` (background color). Each is one hex color, or a list of them for a gradient where the mod draws one (heading, inline code, quote bars, code block borders, thematic breaks and table borders); elsewhere the first color is used. Inline code without a `bg` takes its colorscheme's code background, or a shade between the `Normal` background and foreground when the colorscheme has none; its `padding` text is drawn on both sides of the code inside that background, and `padding = ''` removes it. They are applied on top of the mod's own highlight groups, so whatever they leave unset keeps following your colorscheme: `list = { fg = '#89b4fa', l2 = { fg = '#cba6f7' } }`, `inline_code = { fg = '#f38ba8', bg = { '#313244', '#45475a' } }`, `quote = { fg = { '#89b4fa', '#cba6f7' } }`. The `colors` key of earlier versions still works: it becomes `fg`, except in `table.row_stripes`, where it becomes `bg`.

`heading`, `code_block`, `table`, `thematic_break`, `latex`, `image`, `html_tag` and `html_block`, and every variant inside them, also take `max_width`. It replaces the top-level `max_width` for that mod or variant, so it can be narrower or wider; a variant without one uses its mod's, and a mod without one uses the top level. The window still wins when it is narrower. In a 160-column window, `max_width = 80, mods = { table = { max_width = 120 }, heading = { h1 = { max_width = 60 } } }` renders `h1` at 60 columns, tables at 120 and everything else at 80. An `<img>` takes the `max_width` of the mod that renders it: `html_tag` inside a paragraph, `html_block` inside an HTML block.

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

`heading` takes the same keys at the top and inside `h1`…`h6`: `icon`, `fg` (one hex color, or a list of them for a gradient: `fg = { '#ffff00', '#ff0000' }`), `bg` (background behind the heading: on a pill it replaces the gradient fill, and the pill text takes `fg`), `style` (`pill`, `accent` or `muted`), `pill_caps` (`{ left, right }`), `pill_padding` (text on each side of a pill label), `icon_gap` (text between the icon and the heading), `icon_position` (`top`, `middle` or `bottom`: the row of a scaled heading the icon sits on), `fill_foreground` (text color on a pill), `enabled` and one table per renderer, which takes all of these keys too: `graphics = { icon, fg, font, line_height }`, `typeface = { icon, fg, bg, font, symbols, rows }`, `toilet = { icon, fg, bg, font }`, `figlet = { icon, fg, bg, font }` and `plain = { icon, fg, bg }`. A key at the top applies to every level, and the same key inside `hN` overrides it for that level only, so `{ icon = '#', h6 = { typeface = { rows = 3 } } }` gives `h6` the shared icon and its own size. `icon`, `fg` and `bg` outside a renderer table apply to every renderer of that level, while a renderer's own `icon`, `fg` or `bg` only apply when that renderer draws the heading; `plain` is used whenever a heading is drawn at text size (with the `plain` renderer, or when the active renderer has no size for that level). By default only `plain` has icons (`󰉫`…`󰉰`), so scaled headings show none; `icon = ''` hides one. A level is scaled when the renderer has what it needs (a font, plus `rows` or `line_height`). Without `fg`, headings use `gradient.colors`.

A heading drops its markdown syntax, so `### Built with [Neovim](https://neovim.io)` reads "Built with Neovim". With `link_color = true` (off by default), the text of a link is drawn in the link color, as GitHub does, and the rest of the heading keeps its gradient. The color is `ScaledMarkdownHeadingLink`, which takes the colorscheme's link color (`@markup.link.label`, then `@markup.link`, then `Identifier`) and can be overridden with `vim.api.nvim_set_hl`. It applies to the `graphics` renderer and to the `accent` and `muted` styles. A pill keeps its colors, since link text on the gradient fill would be hard to read, and the `typeface`, `toilet` and `figlet` renderers draw a heading in one gradient.

`quote` takes `bar`, `icon`, `title`, `color` and `enabled`, at the top for every quote and inside an upper-case key for one `[!TYPE]` callout (the marker is case-insensitive). `color` is the highlight group used for the title and the bar; plain quotes without it use the gradient. GitHub callouts (`NOTE`, `TIP`, `IMPORTANT`, `WARN`, `WARNING`, `CAUTION`) and Obsidian callouts (`ABSTRACT`, `SUMMARY`, `TLDR`, `INFO`, `TODO`, `HINT`, `SUCCESS`, `CHECK`, `DONE`, `QUESTION`, `HELP`, `FAQ`, `ATTENTION`, `FAILURE`, `FAIL`, `MISSING`, `DANGER`, `ERROR`, `BUG`, `EXAMPLE`, `QUOTE`, `CITE`) come built in. Override any field, or add new types with upper-case letter-only keys such as `STAR`.

`code_block` shows the language's icon before its name in the top border. `icon`, `min_width`, `horizontal_padding`, `diagram` and `enabled` apply to every block at the top and to one language inside `languages.<name>` (case-insensitive, aliases like `py` or `sh` included). `languages` is merged with the built-in Nerd Font table, so you only list what you want to change. Languages without an entry use `languages.unknown`. Icons need a Nerd Font.

`latex` renders math in pure Lua, with no LaTeX install. Display math (`$$…$$` on its own lines) is laid out in two dimensions like TeX: fractions are stacked over a rule, `\lim`/`\sum`/`\prod` take their limits above and below, `\left(`…`\right)` delimiters grow with their content, roots get a bar, and `pmatrix`, `bmatrix`, `cases`, `aligned` and friends are aligned by column. The baseline sits on the source row, and lines that do not fit in the block's rows continue above or below it. Inline math (`$…$`) on a line of its own is laid out the same way. Inside a sentence it stays on one line, as in TeX's text style: `\frac{a}{b}` becomes `a/b`, roots get a combining overline (`√x̅+̅1̅`), and scripts without a Unicode form fall back to `x^(…)`. `command_symbols` maps command names (without the backslash) to their output, so you can override built-ins or add your own. Display math starts at the left; set `center_display_math = true` to center it.

With `highlight_symbols`, each kind of symbol gets its own highlight group, linked to a standard treesitter group so it follows your colorscheme: `ScaledMarkdownLatexNumber` (`@number`), `ScaledMarkdownLatexOperator` (`@operator`), `ScaledMarkdownLatexRelation` (`@keyword.operator`), `ScaledMarkdownLatexGreek` (`@variable.builtin`), `ScaledMarkdownLatexSymbol` (`@constant.builtin`), `ScaledMarkdownLatexLargeOperator` (`@keyword`), `ScaledMarkdownLatexFunction` (`@function.builtin`) and `ScaledMarkdownLatexDelimiter` (`@punctuation.bracket`). Everything else uses `ScaledMarkdownLatex` (`@markup.math`). Override any of them with `vim.api.nvim_set_hl`, or set `highlight_symbols = false` to draw the whole formula in one color.

Where pictures are drawn (see [Pictures](#pictures)) and [RaTeX](https://github.com/erweixin/RaTeX) is installed, display math and math alone on its line are drawn as a picture, typeset like TeX: real fraction bars, tall roots and delimiters, matrices and environments. RaTeX is a single binary with its fonts built in, with no TeX install or browser. Its release names the binary `render`, too generic for your `PATH`, so install it as `ratex-render`, or set `command` to its full path. `:checkhealth scaled_markdown` says whether it was found.

- `renderer`: `auto` (the default) and `picture` draw pictures when the command runs and the terminal shows them, and the text layout above otherwise; `picture` also makes `:checkhealth` warn when the command is missing. `text` always uses the text layout.
- Math inside a sentence is drawn as a picture of one row, as on GitHub, on the baseline of the text. A terminal does not report where that is, so `baseline` says which share of a row lies below it: about 0.23 for JetBrains Mono and 0.28 for 0xProto. Raise it when formulas sit too low. One that is too tall for a row, and one that a wrapped line would split, stays text as described above. On the line you edit, in insert and replace mode, its source shows. A formula that is all of a list item or task, `- $$x = 1$$`, counts as alone on its line and keeps its marker.
- Math in a table cell is drawn in its cell. In a cell that wraps it stays text.
- Math in a heading is drawn at the size and in the color of the heading, with the `graphics` renderer and ImageMagick. Other renderers show its Unicode text.
- Full screen (`f`) draws a formula again at the size that fits the screen, at most four times the size of the text, so it stays sharp; a formula wider than the screen is drawn smaller to show all of it.
- A formula wider than the text width (or `max_width`) keeps its size and shows its left part. On its line `l` and `h` move it by eight columns, or by a count of them (`3l`). An edge with more of the formula behind it fades into the background over four columns, and an edge the formula ends at stays sharp. `images.keys = { pan_left = ..., pan_right = ... }` changes the keys, and `false` turns one off. A picture that is moved or cut into slices is resized once, and each part is cut from that copy; the parts one and two steps to either side are made ahead, so a step shows at once. The copies are kept in `stdpath('cache')/scaled_markdown/generated/sized`, up to 32 MB, so a document opened again does not resize its pictures again. The copy of a picture the plugin generates, such as a formula, holds at most 256 colors, picked once for the whole picture, so its parts need no color reduction of their own; a photo keeps all of its colors until it is drawn. On the line of a formula wider than its room, `-` shows it a quarter smaller, down to the size that fits the room, and `+` a quarter larger, back up to its own size, where it starts; the picture on screen stays until the new size is ready. `images.keys.zoom_in` and `zoom_out` change the keys, and `false` turns one off.
- As on GitHub, a ` ```math ` code block is display math, and `` $`x^2`$ `` is inline math without its backticks. `\label{…}` draws nothing and is left out.
- The formula is drawn at about the size of the text around it (0.8 of the cell height), in the color of `ScaledMarkdownLatex` on a transparent background. With `highlight_symbols`, each symbol keeps the color of its group in the picture too. A picture keeps its size and only shrinks to fit the window or `max_width`; `center_display_math` centers it.
- While a picture is being made, while you edit the block in insert or replace mode, and where pictures cannot be drawn, the block is laid out as text.
- A formula RaTeX cannot draw shows its source in the `ScaledMarkdownLatexError` color (linked to `DiagnosticError`), as GitHub shows math it cannot render, with RaTeX's message as a diagnostic on the block's first line.
- Pictures are kept in Neovim's cache folder, so a formula is drawn once. Each formula is drawn alone, so a `\def` reaches only the formula it is in.

`symbols` lists the character classes `typeface` may draw with: `solid`, `half` (or `hhalf`/`vhalf`), `quad`, `block`, `sextant`, `octant`, `braille`, `eighth` and `wedge`. A `-` prefix removes a class. More classes give finer shapes, but only if the terminal can draw them:

- `solid`, `half`, `quad` and `eighth` come from the Block Elements range, which almost every monospace font has, including Menlo and SF Mono on macOS
- `sextant`, `octant` and `wedge` come from newer Unicode ranges. Terminals such as foot, Kitty, WezTerm and Ghostty draw them on their own, but others depend on the font and may show gaps or fallback glyphs
- `wedge` adds diagonal edges. It smooths slanted strokes but can leave small spikes, so it is not on by default

When `symbols` is not set, the plugin picks `octant+solid+half+quad+eighth`, `sextant+solid+half+quad+eighth` in iTerm2, which draws sextants but not octants on its own, or `solid+half+quad+eighth` in macOS Terminal, which draws these characters from the font. If headings show broken or missing pieces in another terminal, set `symbols = 'solid+half+quad+eighth'`. Gaps between rows usually mean the terminal's line spacing is above 1.0.

`list` takes `icon` and `enabled` at the top and inside `l1`…`l4`; deeper lists cycle through the levels, and adding `l5` and beyond extends the cycle. `checkbox` takes them at the top and inside `checked` and `unchecked`, and `link` at the top (labeled links) and inside `autolink`.

`table` takes `fg` for its borders and cell text (one hex color or a list for a gradient along the borders; `gradient.colors` when not set) and `bg` for its background, and can separate body rows without adding lines: `row_underline` draws a thin colored underline at the bottom of every body row but the last, and `row_stripes` gives every second body row a slightly lighter background. Both are off by default and take `fg` and `bg`, each one hex color or a list of them for a gradient across the row: in `row_underline`, `fg` is the color of the underline and `bg` the background of the underlined line; in `row_stripes`, `bg` is the stripe and `fg` the text on it. Without colors, they blend the `Normal` background toward its text color (an underline color needs a terminal that supports colored underlines, such as Kitty, iTerm2 or WezTerm), and `ScaledMarkdownTableRowUnderline` and `ScaledMarkdownTableRowStripe` can also be overridden with `vim.api.nvim_set_hl`.

`html_tag` renders HTML inside paragraphs (`<kbd>Ctrl</kbd>`, `<b>…</b>`, `<br>`) and `html_block` renders HTML blocks (`<div align="center">…</div>`, `<details>`). Both hide the tag markup and style the content by element: `b`, `strong`, `summary` and `h1`–`h6` are bold, `i`, `em`, `cite`, `var` and `dfn` italic, `u` and `ins` underlined, `s`, `del` and `strike` struck through, `mark` highlighted, `kbd` drawn as a padded key, `code`, `samp` and `tt` as code, `sub` and `sup` with `ScaledMarkdownHtmlScript`, `small` dimmed and `a` as a link with its icon. `img` and `video` become their icon followed by the `alt` text, `title` or file name, void elements such as `br` and `hr` are hidden, and comments are dimmed unless `conceal_comments` is set. Other elements (`div`, `span`, `p`, …) only lose their tags. `elements` maps a lower-case tag name to `{ highlight, padding, icon, enabled }`, is merged with the built-in table, and lets you style any tag; the same keys at the top apply to every element. Tags inside code spans stay untouched, and no HTML parser is needed.

Available mods: `heading`, `text`, `inline_code`, `latex`, `link`, `link_reference`, `image`, `list`, `checkbox`, `quote`, `code_block`, `table`, `thematic_break`, `html_tag`, `html_block`.

## Usage

| Command                            | Action                                       |
| ---------------------------------- | -------------------------------------------- |
| `:ScaledMarkdown enable`           | Render the current buffer                    |
| `:ScaledMarkdown disable`          | Stop rendering the current buffer            |
| `:ScaledMarkdown toggle`           | Toggle rendering for the current buffer      |
| `:ScaledMarkdown refresh`          | Clear the art cache and redraw every buffer  |
| `:ScaledMarkdown renderer <name>`  | Switch the renderer at runtime               |

The same actions are available from Lua:

```lua
local scaled_markdown = require('scaled_markdown')

scaled_markdown.enable()
scaled_markdown.disable()
scaled_markdown.toggle()
scaled_markdown.set_renderer('typeface')
```

Run `:checkhealth scaled_markdown` to see which renderers your setup supports, whether the terminal cell size could be measured, whether pictures can be drawn, and whether `mmdc` was found for diagrams.

## Architecture

The code uses vertical slicing:

```
lua/scaled_markdown/
├── init.lua          public API and mod list
├── health.lua        :checkhealth entry point
├── core/             shared infrastructure
│   ├── font/         TrueType/CFF parsing, font discovery and matching
│   ├── raster/       outline flattening and coverage rasterization
│   ├── symbolize/    bitmap to Unicode symbol fitting
│   ├── text_art/     renderers, caching and async rendering
│   ├── terminal/     Kitty graphics protocol and cell size detection
│   ├── render/       pipeline, extmarks, viewport and reveal ranges
│   ├── highlight/    gradients and theme color resolution
│   ├── html/         HTML tag parsing, element pairing and rendering
│   └── ...
└── mods/             one folder per markdown element
    └── <mod>/        init, query, render, highlight, default_config, config_props
```

`core` holds everything that is shared. Each folder in `mods` holds a single markdown element with its own Tree-sitter query, renderer, highlights and default config. Every mod uses the same file names, so a new element is added by copying that layout and registering it in `init.lua`.

## Development

The project is plain Lua with [LuaCATS](https://luals.github.io/wiki/annotations/) annotations.

```sh
make test     # run the headless Neovim test suite
make lint     # lua-language-server type check
make format   # format with stylua
make check    # lint + format check
make          # check + test
```

# Contributors

Thanks to everyone who has contributed to this project! 💙

<!-- contributors:start - generated by the README workflow, do not edit -->
<p align="center">
<a href="https://github.com/ETieppo" title="ETieppo · 116 commits"><img src="assets/contributors/ETieppo.svg" width="168" alt="Tieppo"/></a><a href="https://github.com/roest1" title="roest1 · 67 commits"><img src="assets/contributors/roest1.svg" width="168" alt="Riley Oest"/></a><a href="https://github.com/robertnabbe" title="robertnabbe · 2 commits"><img src="assets/contributors/robertnabbe.svg" width="168" alt="Robert Nabbe"/></a>
</p>
<!-- contributors:end -->

## License

[GPL-3.0](LICENSE) © Emerson A. Tieppo Jr.
[MIT](LICENSE-MIT) © Emerson A. Tieppo Jr.
