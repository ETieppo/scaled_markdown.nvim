# LaTeX math

The `latex` mod draws math as text everywhere, and as typeset pictures where the terminal and [RaTeX](https://github.com/erweixin/RaTeX) allow it.

## Math as text

`latex` renders math in pure Lua, with no LaTeX install. Display math (`$$…$$` on its own lines) is laid out in two dimensions like TeX: fractions are stacked over a rule, `\lim`/`\sum`/`\prod` take their limits above and below, `\left(`…`\right)` delimiters grow with their content, roots get a bar, and `pmatrix`, `bmatrix`, `cases`, `aligned` and friends are aligned by column. The baseline sits on the source row, and lines that do not fit in the block's rows continue above or below it.

Inline math (`$…$`) on a line of its own is laid out the same way. Inside a sentence it stays on one line, as in TeX's text style: `\frac{a}{b}` becomes `a/b`, roots get a combining overline (`√x̅+̅1̅`), and scripts without a Unicode form fall back to `x^(…)`.

`command_symbols` maps command names (without the backslash) to their output, so you can override built-ins or add your own.

Display math starts at the left; set `center_display_math = true` to center it.

## Colors

With `highlight_symbols`, each kind of symbol gets its own highlight group, linked to a standard treesitter group so it follows your colorscheme: `ScaledMarkdownLatexNumber` (`@number`), `ScaledMarkdownLatexOperator` (`@operator`), `ScaledMarkdownLatexRelation` (`@keyword.operator`), `ScaledMarkdownLatexGreek` (`@variable.builtin`), `ScaledMarkdownLatexSymbol` (`@constant.builtin`), `ScaledMarkdownLatexLargeOperator` (`@keyword`), `ScaledMarkdownLatexFunction` (`@function.builtin`) and `ScaledMarkdownLatexDelimiter` (`@punctuation.bracket`). Everything else uses `ScaledMarkdownLatex` (`@markup.math`). Override any of them with `vim.api.nvim_set_hl`, or set `highlight_symbols = false` to draw the whole formula in one color.

## Math as pictures

Where pictures are drawn (see [Pictures](pictures.md)) and [RaTeX](https://github.com/erweixin/RaTeX) is installed, display math and math alone on its line are drawn as a picture, typeset like TeX: real fraction bars, tall roots and delimiters, matrices and environments.

RaTeX is a single binary with its fonts built in, with no TeX install or browser. Its release names the binary `render`, too generic for your `PATH`, so install it as `ratex-render`, or set `command` to its full path. `:checkhealth scaled_markdown` says whether it was found.

- `renderer`: `auto` (the default) and `picture` draw pictures when the command runs and the terminal shows them, and the text layout above otherwise; `picture` also makes `:checkhealth` warn when the command is missing. `text` always uses the text layout.
- The formula is drawn at about the size of the text around it (0.8 of the cell height), in the color of `ScaledMarkdownLatex` on a transparent background. With `highlight_symbols`, each symbol keeps the color of its group in the picture too. A picture keeps its size and only shrinks to fit the window or `max_width`; `center_display_math` centers it.
- Math inside a sentence is drawn as a picture of one row, as on GitHub, on the baseline of the text. A terminal does not report where that is, so `baseline` says which share of a row lies below it: about 0.23 for JetBrains Mono and 0.28 for 0xProto. Raise it when formulas sit too low. One that is too tall for a row, and one that a wrapped line would split, stays text as described above. On the line you edit, in insert and replace mode, its source shows. A formula that is all of a list item or task, `- $$x = 1$$`, counts as alone on its line and keeps its marker.
- Math in a table cell is drawn in its cell. In a cell that wraps it stays text.
- Math in a heading is drawn at the size and in the color of the heading, with the `graphics` renderer and ImageMagick. Other renderers show its Unicode text.
- As on GitHub, a ` ```math ` code block is display math, and `` $`x^2`$ `` is inline math without its backticks. `\label{…}` draws nothing and is left out.
- Full screen (`f`) draws a formula again at the size that fits the screen, at most four times the size of the text, so it stays sharp; a formula wider than the screen is drawn smaller to show all of it.

### Wide formulas

- A formula wider than the text width (or `max_width`) keeps its size and shows its left part. On its line `l` and `h` move it by eight columns, or by a count of them (`3l`). An edge with more of the formula behind it fades into the background over four columns, and an edge the formula ends at stays sharp. `images.keys = { pan_left = ..., pan_right = ... }` changes the keys, and `false` turns one off.
- On the line of a formula wider than its room, `-` shows it a quarter smaller, down to the size that fits the room, and `+` a quarter larger, back up to its own size, where it starts; the picture on screen stays until the new size is ready. `images.keys.zoom_in` and `zoom_out` change the keys, and `false` turns one off.
- A picture that is moved or cut into slices is resized once, and each part is cut from that copy; the parts one and two steps to either side are made ahead, so a step shows at once. The copies are kept in `stdpath('cache')/scaled_markdown/generated/sized`, up to 32 MB, so a document opened again does not resize its pictures again. The copy of a picture the plugin generates, such as a formula, holds at most 256 colors, picked once for the whole picture, so its parts need no color reduction of their own; a photo keeps all of its colors until it is drawn.

### Caching and errors

- While a picture is being made, while you edit the block in insert or replace mode, and where pictures cannot be drawn, the block is laid out as text.
- A formula RaTeX cannot draw shows its source in the `ScaledMarkdownLatexError` color (linked to `DiagnosticError`), as GitHub shows math it cannot render, with RaTeX's message as a diagnostic on the block's first line.
- Pictures are kept in Neovim's cache folder, so a formula is drawn once. Each formula is drawn alone, so a `\def` reaches only the formula it is in.
