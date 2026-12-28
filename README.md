# scaled_markdown.nvim

Markdown rendering for Neovim with **scaled headings**.

Most markdown plugins can only change colors and add icons, because a terminal cell is always the same size. `scaled_markdown.nvim` gets around this by drawing headings as large text, either as real images through the Kitty graphics protocol or as Unicode block-character art. Everything else in the document (lists, quotes, tables, code blocks, links and more) is rendered in place with extmarks and conceal.

## Features

- **Scaled headings** with a per-level size, a theme-aware color gradient, icons and pill-shaped line styles
- **Five renderers**, with automatic fallback when one is not available, and a pure Lua font engine that needs no external tool
- **Full set of markdown elements**: text emphasis, inline code, links, link references, images, lists, checkboxes, block quotes with GitHub and Obsidian callouts, code blocks, tables, thematic breaks, LaTeX math and HTML tags
- **Pictures, GIFs and videos** drawn in place, with full screen and zoom
- **Mermaid diagrams and typeset math** drawn as pictures
- **Links you can follow** with `<CR>`: anchors, files and web addresses
- **Reveal on cursor**: the raw markdown comes back on the cursor line and in visual selections
- **Viewport rendering** with debounced updates, so large files stay fast
- **Modular design**: each markdown element can be configured or turned off on its own
- **Works inside tmux**, and `:checkhealth` tells what your setup supports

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

With [RaTeX](https://github.com/erweixin/RaTeX), math is typeset as pictures:

<img src="./assets/latex_pictures.png">

A formula wider than the text moves with `h` and `l`, and `-` shrinks it to fit. `f` shows it full screen, where `+` and `-` zoom:

<img src="./assets/latex_wide.gif">

#### Mermaid

<img src="./assets/mermaid.png">

A diagram taller than the window comes in slices, and `j` and `k` move through it a row at a time:

<img src="./assets/mermaid_tall.gif">

#### Don't you like the colors?

No worries! You can customize them all, see [Mods](#mods).

<img src="./assets/colors.png">

## Requirements

- Neovim **0.12+**
- Tree-sitter parsers `markdown` and `markdown_inline`

Optional:

| Tool                                                              | What it adds                                                        |
| ----------------------------------------------------------------- | ------------------------------------------------------------------- |
| A Nerd Font                                                       | The default icons                                                   |
| ImageMagick (`magick`)                                            | Pictures, diagrams and typeset math                                 |
| `ffmpeg`                                                          | Videos                                                              |
| `mpv`                                                             | The sound of videos, off by default                                 |
| [mermaid-cli](https://github.com/mermaid-js/mermaid-cli) (`mmdc`) | Mermaid diagrams ([setup](docs/diagrams.md#installing-mermaid-cli)) |
| [RaTeX](https://github.com/erweixin/RaTeX) (`ratex-render`)       | Typeset math ([setup](docs/latex.md#math-as-pictures))              |
| `toilet`, `figlet`                                                | The renderers of the same name                                      |

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
return {
  'etieppo/scaled_markdown.nvim',
  ft = 'markdown',
  opts = {},
}
```

Without a plugin manager, call `require('scaled_markdown').setup({})`.

## Terminal support

| Terminal                                                                         | Scaled headings | Pictures, diagrams, typeset math | Videos and animated images             |
| -------------------------------------------------------------------------------- | --------------- | -------------------------------- | -------------------------------------- |
| WezTerm, foot, Konsole, xterm, Windows Terminal, iTerm2, contour, mlterm (sixel) | As images       | Yes                              | Play                                   |
| Kitty 0.28+, Ghostty (Kitty graphics protocol)                                   | As images       | Yes                              | Play (Ghostty 1.4+, not in tmux)       |
| Any other                                                                        | As text art     | No                               | No                                     |

> [!IMPORTANT]
> Pictures, videos, diagrams and typeset math also need ImageMagick. Without it, or on any other terminal, images show their icon and label, Mermaid blocks stay code blocks and math is laid out as text.

> [!WARNING]
> - **Another image plugin on Kitty or Ghostty**, such as [snacks.nvim](https://github.com/folke/snacks.nvim), draws the same images a second time. Turn off its images in documents (`image = { doc = { enabled = false } }` in snacks) or the ones here (`images = { enabled = false }`), or [let both share the document](docs/pictures.md#with-another-image-plugin).
> - **iTerm2**: headings only blend in when the background of the iTerm2 profile matches the colorscheme.
> - **xterm**: turn sixel on with enough colors, `xterm -ti vt340 -xrm 'XTerm*numColorRegisters: 256'`.
> - **tmux with Kitty or Ghostty**: needs tmux 3.3+ and the `RGB` feature, `set -as terminal-features ',xterm*:RGB'`. The plugin turns on `allow-passthrough` for its own pane and restores it on exit; with `terminal.allow_tmux_passthrough = false` you set it yourself.
> - **tmux with a sixel terminal**: needs a tmux built with sixel support, and `set -g focus-events on` to bring the pictures back when you return from another tmux window.
> - **Text art with broken or missing pieces**: set `symbols = 'solid+half+quad+eighth'` in `mods.heading.typeface`.

The protocol is detected on its own; `terminal.graphics_protocol` overrides it. See [Terminals](docs/terminals.md) for the limits of each one.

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
  videos = {
    ffmpeg = 'ffmpeg',
    frame_rate = 12,
    format = 'auto',
    sound = {
      enabled = false,
      command = 'mpv',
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

| Option                                                      | What it does                                                                                     |
| ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `renderer`                                                  | How headings are drawn, see [Renderers](#renderers)                                              |
| `max_width`                                                 | The widest the rendering gets, in columns. Not set: the full text width of the window            |
| `gradient.colors`                                           | One hex color or a list, such as `{ '#89b4fa', '#cba6f7' }`. Not set: taken from the colorscheme |
| `gradient.fill_foreground`                                  | Text color of headings drawn on a gradient fill                                                  |
| `terminal.graphics_protocol`                                | `auto`, `kitty_placeholder`, `sixel` or `none`                                                   |
| `terminal.cell_width_pixels`, `terminal.cell_height_pixels` | The cell size, when it cannot be measured                                                        |
| `terminal.allow_tmux_passthrough`                           | Lets the plugin turn on `allow-passthrough` for its own tmux pane                                |
| `images.enabled`                                            | Draw pictures                                                                                    |
| `images.command`                                            | The ImageMagick command                                                                          |
| `images.animate`                                            | Play animated images and videos. `false` keeps them still                                        |
| `images.smooth_scroll`                                      | Scroll past pictures a row at a time                                                             |
| `videos.ffmpeg`                                             | The ffmpeg command                                                                               |
| `videos.frame_rate`                                         | Frames a video plays each second, at least 1. Lowered by itself when it cannot keep up           |
| `videos.format`                                             | `jpeg` plays videos as JPEG in WezTerm with `kitty_placeholder`. `auto` follows the protocol     |
| `videos.sound.enabled`                                      | Play the sound of a video you start. Off by default, needs mpv                                   |
| `videos.sound.command`                                      | The mpv command                                                                                  |

### Keys

Each key is mapped only while the cursor is on something it works on, so it keeps its meaning everywhere else. `false` turns one off.

| Key         | Where                                      | Action                                  | Option                                       |
| ----------- | ------------------------------------------ | --------------------------------------- | -------------------------------------------- |
| `<CR>`      | A link                                     | Follow it                               | `links.keys.follow`                          |
| `<CR>`      | A still picture                            | Open it in the system's viewer          | `images.keys.open`                           |
| `<CR>`      | A video or an animated image               | Play and pause                          | `images.keys.play`                           |
| `f`         | A picture, diagram or formula              | Full screen; `f`, `q` or `<Esc>` leaves | `images.keys.fullscreen`                     |
| `h` / `l`   | A wide diagram or formula, and full screen | Move sideways                           | `images.keys.pan_left`, `pan_right`          |
| `zh` / `zl` | A wide code block                          | Move sideways                           | `mods.code_block.keys.pan_left`, `pan_right` |
| `+` / `-`   | A wide diagram or formula, and full screen | Zoom                                    | `images.keys.zoom_in`, `zoom_out`            |

### Renderers

| Renderer   | How it draws headings                                             | Requirements                                                  |
| ---------- | ----------------------------------------------------------------- | ------------------------------------------------------------- |
| `graphics` | Real anti-aliased images                                          | A [supported terminal](#terminal-support) and `termguicolors` |
| `typeface` | Glyphs rasterized from a system font into octant/block characters | An installed TrueType/OpenType font                           |
| `toilet`   | Text art from `toilet` fonts                                      | The `toilet` binary                                           |
| `figlet`   | Text art from `figlet` fonts                                      | The `figlet` binary                                           |
| `plain`    | No scaling, only styling                                          | Nothing                                                       |

If the configured renderer is not available, the plugin tries the others in this order: `graphics` → `typeface` → `toilet` → `figlet`.

### Mods

Each element is a mod, configured under `mods.<name>`. A key at the top of a mod applies to all of its variants, and the same key inside a variant overrides it there:

```lua
mods = {
  heading = {
    fg = { '#89b4fa', '#cba6f7' },
    h1 = { graphics = { line_height = 4 } },
    h6 = { fg = '#a6adc8' },
  },
  list = { icon = '-', l2 = { icon = '+' } },
  quote = { STAR = { icon = '★ ', title = 'Star', color = 'Special' } },
  code_block = { languages = { python = { min_width = 60 } } },
  table = { max_width = 120, row_stripes = { enabled = true } },
  link_reference = { enabled = false },
}
```

Every mod and variant takes:

| Key         | What it does                                                                                                                             |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `enabled`   | `false` leaves the element untouched                                                                                                     |
| `fg`, `bg`  | Text and background color: one hex color, or a list for a gradient                                                                       |
| `max_width` | Replaces the top-level `max_width`, in `heading`, `code_block`, `table`, `thematic_break`, `latex`, `image`, `html_tag` and `html_block` |

And its own keys:

| Mod                      | Variants                         | Keys                                                                                                                           |
| ------------------------ | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `heading`                | `h1`…`h6`, and one per renderer  | See [below](#heading-keys)                                                                                                     |
| `text`                   |                                  | `conceal_delimiters`                                                                                                           |
| `inline_code`            |                                  | `delimiter_replacement`, `padding`                                                                                             |
| `latex`                  |                                  | `renderer` (`auto`, `picture` or `text`), `command`, `baseline`, `center_display_math`, `highlight_symbols`, `command_symbols` |
| `link`                   | `autolink`                       | `icon`                                                                                                                         |
| `link_reference`         |                                  | `icon`                                                                                                                         |
| `image`                  |                                  | `icon`                                                                                                                         |
| `list`                   | `l1`…`l4`, and deeper            | `icon`                                                                                                                         |
| `checkbox`               | `checked`, `unchecked`           | `icon`                                                                                                                         |
| `quote`                  | The callout type, such as `NOTE` | `bar`, `icon`, `title`, `color` (a highlight group)                                                                            |
| `code_block`             | `languages.<name>`               | `icon`, `min_width`, `horizontal_padding`, `keys`, `diagram` (`enabled`, `command`, `puppeteer_config`)                        |
| `table`                  |                                  | `cell_padding`, `min_column_width`, `row_underline` and `row_stripes` (`enabled`, `fg`, `bg`)                                  |
| `thematic_break`         |                                  | `character`                                                                                                                    |
| `html_tag`, `html_block` | `elements.<tag>`                 | `icon`, `padding`, `highlight`, `conceal_comments`                                                                             |

#### Heading keys

| Key                         | What it does                                                                                  |
| --------------------------- | --------------------------------------------------------------------------------------------- |
| `style`                     | `pill` (default), `accent` (default of `h5`) or `muted` (default of `h6`)                     |
| `icon`, `icon_gap`          | The icon, and the text between it and the heading                                             |
| `icon_position`             | The row of a scaled heading the icon sits on: `top`, `middle` or `bottom`                     |
| `pill_caps`, `pill_padding` | The ends of a pill (`{ left, right }`), and the text on each side of its label                |
| `fill_foreground`           | Text color on a pill. With `bg` set, the pill loses its gradient fill and the text takes `fg` |
| `link_color`                | `true` draws links inside headings in the link color                                          |
| `graphics`                  | `font`, `line_height`                                                                         |
| `typeface`                  | `font`, `rows`, `symbols`                                                                     |
| `toilet`, `figlet`          | `font`                                                                                        |
| `plain`                     | Used when a heading is drawn at text size                                                     |

The renderer tables also take the keys above them, for that renderer only. [Mods](docs/mods.md) has a full example and explains how each element uses its keys.

## Usage

| Command                           | Action                                      |
| --------------------------------- | ------------------------------------------- |
| `:ScaledMarkdown enable`          | Render the current buffer                   |
| `:ScaledMarkdown disable`         | Stop rendering the current buffer           |
| `:ScaledMarkdown toggle`          | Toggle rendering for the current buffer     |
| `:ScaledMarkdown refresh`         | Clear the art cache and redraw every buffer |
| `:ScaledMarkdown renderer <name>` | Switch the renderer at runtime              |

The same actions are available from Lua:

```lua
local scaled_markdown = require('scaled_markdown')

scaled_markdown.enable()
scaled_markdown.disable()
scaled_markdown.toggle()
scaled_markdown.set_renderer('typeface')
```

Run `:checkhealth scaled_markdown` to see which renderers your setup supports, whether the terminal cell size could be measured, whether pictures can be drawn, and whether `mmdc` was found for diagrams.

## Good to know

- Opening a document never reaches the network: remote images keep their label, and the browser that draws diagrams resolves no host names.
- mermaid-cli is large: it needs Node.js 22.13+ and a Chromium-family browser, about 460 MB of packages plus the browser.
- RaTeX names its binary `render`. Install it as `ratex-render`, or set `mods.latex.command` to its path.
- A long video keeps several processor cores busy while it plays. `images.animate = false` keeps every picture still.
- `videos.frame_rate` takes any rate, such as 30, 60 or 144, and a video that cannot be converted that fast plays at a lower one. A higher rate uses more processor and battery, mostly to convert the frames: in one test, 60 took about three to five times the processor time of 12. A rate above the video's own only repeats frames, so 24 or 30 suits most videos.

## Documentation

How each part works, beyond its options:

- [Mods](docs/mods.md): how keys cascade, and what each element does with them
- [Pictures and video](docs/pictures.md): formats, size, scrolling, full screen and playback
- [Mermaid diagrams](docs/diagrams.md): installing mermaid-cli, colors, security and zoom
- [LaTeX math](docs/latex.md): the text layout, the highlight groups and RaTeX
- [Links](docs/links.md): what each kind of link opens
- [Terminals](docs/terminals.md): protocols, sixel limits, WezTerm and tmux

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) covers the architecture, the development setup, the code style and how to get a change merged.

# Contributors

Thanks to everyone who has contributed to this project! 💙

<!-- contributors:start - generated by the README workflow, do not edit -->
<p align="center">
<a href="https://github.com/ETieppo" title="ETieppo · 133 commits"><img src="assets/contributors/ETieppo.svg" width="168" alt="Tieppo"/></a><a href="https://github.com/roest1" title="roest1 · 74 commits"><img src="assets/contributors/roest1.svg" width="168" alt="Riley Oest"/></a><a href="https://github.com/robertnabbe" title="robertnabbe · 2 commits"><img src="assets/contributors/robertnabbe.svg" width="168" alt="Robert Nabbe"/></a>
</p>
<!-- contributors:end -->

## License

[GPL-3.0](LICENSE) © Emerson A. Tieppo Jr.
[MIT](LICENSE-MIT) © Emerson A. Tieppo Jr.
