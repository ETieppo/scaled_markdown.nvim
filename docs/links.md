# Links

While the cursor is on a link in a rendered buffer, `<CR>` follows it, the way a click does on GitHub. The key is mapped only while the cursor is on a link, so it keeps its meaning everywhere else, and a mapping of your own for it comes back when the cursor leaves.

- `#anchor` jumps to the heading with that anchor, made the way GitHub makes them (`## Getting Started` is `#getting-started`, and a second `## Setup` is `#setup-1`), or to an HTML element with that `id` or `name`. The jump goes into the jump list, so `<C-o>` comes back.
- A path opens that file in Neovim, relative to the document or, with a leading `/`, to the repository root, as on GitHub. `other.md#usage` opens the file and jumps to its heading. A binary file, such as a picture or a PDF, opens with the system's viewer instead.
- An address with a scheme (`https:`, `mailto:`, …) and an autolink open with the system's handler through `vim.ui.open`.
- Reference links (`[text][label]`, `[label][]`, `[label]`) follow their definition.

`links.keys = { follow = ... }` changes the key, and `false` turns it off.
