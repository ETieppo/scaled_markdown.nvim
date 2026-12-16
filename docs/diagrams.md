# Mermaid diagrams

Where pictures are drawn (see [Pictures](pictures.md)), a closed ` ```mermaid ` block shows its diagram instead of its source. [mermaid-cli](https://github.com/mermaid-js/mermaid-cli) draws it. Without the command, or with `enabled = false`, the block stays a code block. `:checkhealth scaled_markdown` says whether `mmdc` was found.

## Settings

The settings are the `diagram` key of the `code_block` mod, `mods.code_block.diagram = { enabled = true, command = 'mmdc', puppeteer_config = nil }` by default. Like every `code_block` key it cascades into the languages, and `languages.mermaid.diagram` sets Mermaid alone. The old top-level `diagrams.mermaid` key is still accepted.

## Installing mermaid-cli

mermaid-cli needs Node.js 22.13 or newer and a Chromium-family browser. `npm install -g @mermaid-js/mermaid-cli` installs about 460 MB of packages, and Puppeteer downloads its own Chrome into `~/.cache/puppeteer` unless `PUPPETEER_SKIP_DOWNLOAD` is set.

To use a browser you already have, write a Puppeteer config such as `{ "executablePath": "/usr/bin/chromium" }` and set `mods.code_block.diagram.puppeteer_config` to its path.

## Colors

A diagram follows the colorscheme, dark or light: its background is the one pictures are blended with (`Normal`'s, or the terminal's), its text is `Normal`'s, node fills are blends of the two, borders take the color of `Function` and lines that of `Comment`. Changing the colorscheme draws the diagrams again; going back finds the pictures drawn before, which are kept in `stdpath('cache')/scaled_markdown/generated/mermaid`, up to 64 MB.

## Network and security

mermaid-cli draws in a headless browser, and a node label can hold HTML such as `<img src="https://...">`, which that browser fetched even at Mermaid's default `securityLevel`. So that opening a document never reaches the network, the browser resolves no host names: the plugin adds `--host-resolver-rules=MAP * ~NOTFOUND` to the `args` of the Puppeteer config, after any of your own. Images from the web do not show in a diagram.

mermaid-cli also runs in the plugin's cache folder, not in the folder of the document, because Puppeteer loads a `.puppeteerrc.cjs` it finds from where it runs upward, and that file is code: one in a project you opened is not read. Name the browser to use with `mods.code_block.diagram.puppeteer_config`.

## Size and zoom

- A diagram is drawn at its own size, ten CSS pixels to a column, so its text is the size of the text around it. mermaid-cli fits a diagram into a page 800 pixels wide, which shrank the text of a wide flowchart to a third; the plugin turns that off (`useMaxWidth`) for flowcharts and sequence, state, class and entity diagrams.
- A diagram wider than the text width (or `max_width`) starts fitted to it, so all of it shows. One that would have to shrink below two fifths of its size, where its text stops being readable, keeps its size instead and shows its left part.
- On its line `+` shows it a quarter larger, up to its own size, and `-` a quarter smaller, down to the fitted size; a count takes several steps (`3+`). Once it is wider than its room, `l` and `h` move it, as they do a wide formula, and `j` and `k` go through its slices. To move around it freely, zoom in full screen (`f`).
- The size shown stays until the next one is drawn, and the zoom keeps the middle of the view and the cursor on its part of the diagram.
- `images.keys = { zoom_in = ..., zoom_out = ... }` changes the keys, and `false` turns one off. `max_width` applies to diagrams as to everything else; `mods = { code_block = { max_width = ... } }` gives code blocks and diagrams more room than the text.
- A diagram is drawn at twice its size and shown at its own size, so it stays sharp. Resizing the window or changing the font does not draw it again.

## Tall diagrams

- A diagram taller than the window is cut into slices of about 16 rows, one below the other, each on a row of its block: Neovim cannot scroll through a picture taller than its window, and fitting the height would shrink a tall flowchart until it cannot be read. The cursor stops on each slice, and `f` shows the whole diagram on one screen.
- A block with too few rows for its slices is fitted to the window instead.
- The picture hangs off the last rows of the diagram's source, not off its closing fence: Neovim's Markdown highlighting hides fence lines, and a picture on a hidden line gets no rows of its own and is painted over the text below.
- The fence after the picture has one cost: once the first row of a diagram has scrolled off the top, `<C-e>` and the mouse wheel take its other rows away in one step. `j`, `k` and scrolling up still move it a row at a time.

## Drawing and caching

Each run starts the browser, which takes one to two seconds. Diagrams that change within a third of a second of each other are drawn in one run, and a diagram is drawn once: its picture is kept on disk and found again for the same text and colors, in later sessions too. When one diagram in a run does not parse, mermaid-cli draws none of them, so the plugin draws each alone, three at a time.

## Editing and errors

- In normal mode the cursor steps over a diagram as over a picture. In insert and replace mode the block shows its source, and the new diagram is drawn once you leave.
- A diagram that cannot be drawn keeps its code block, with an error diagnostic on its opening fence that holds mermaid-cli's message, such as `Parse error on line 2` and the place in the line. It is tried again when its text changes, or after `:ScaledMarkdown refresh`.
