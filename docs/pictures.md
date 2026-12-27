# Pictures and video

How pictures are found, sized, drawn and played. The options and keys are listed in the [README](../README.md#configuration).

## What is drawn

On a sixel or Kitty terminal, an image that stands alone on its line, `![alt](path)` or `<img src="path">`, is drawn as a picture. The marker of a list item, task or quote may come before it, it may be the text of a link, and it may be all there is in a table cell.

Everything else keeps showing its icon and label: images that share a line with text, remote and `data:` URLs (fetching them would reach the network each time a document opens), and any image while it is being converted.

- Pictures are converted by ImageMagick (`images.command`, `magick` by default). PNG, JPEG, GIF (its first frame), WebP, BMP and SVG are drawn, each read only as the format its extension names; other files keep their label. ImageMagick runs with size, disk and time limits, so a file that declares a picture over 128 megapixels fails instead of filling memory. Without ImageMagick, images show their label as before.
- An image for GitHub's other theme (a path ending in `#gh-dark-mode-only` or `#gh-light-mode-only`, compared with `'background'`) hides its line, whether or not pictures are drawn, so a logo shipped in two versions shows once.
- A `<picture>` draws the `<source>` whose `media` is `(prefers-color-scheme: dark)` or `(prefers-color-scheme: light)`, whichever matches `'background'`, and otherwise its `<img>`. `:set background=light` shows the other one.
- Tags around an `<img>` on its line, such as `<p align="center"><img src="path"></p>`, do not count as text: the picture is drawn. One inside `<a>` is drawn without the link icon, and so is `[![alt](path)](url)`.
- A path is relative to the document; a leading `/` means the repository root, as on GitHub.

## Images in headings

With the `graphics` renderer, a small image in a heading is drawn beside its text, in its own colors: `# Project ![Logo](logo.png)` or `# <img src="logo.svg" width="32"> Project`.

- It follows GitHub's proportions: it grows as much as the heading text does, stands on the baseline, and obeys `width` and `height` on an `<img>`.
- An image wider than the heading's line, or taller than eight times its text (256 CSS pixels in an H1), is drawn below the heading, which keeps its alt text. Give it a `width` to bring it into the line. Several of them are drawn one under the other, and a centered heading centers them.
- A picture below its heading stays while the cursor shows the heading's source, and its keys work on that line.
- Remote images keep their alt text only. In the line of a heading, an animated image shows its first frame.

### With another image plugin

On a Kitty terminal, a plugin such as [snacks.nvim](https://github.com/folke/snacks.nvim) draws the images of a document too, so each would show twice. Turn off one of the two: `image = { doc = { enabled = false } }` in snacks, or `images = { enabled = false }` here.

To keep both, so that snacks draws only what this plugin leaves as a label, such as remote images and those that share a line with text, use the treesitter predicate `#scaled-markdown-inlaid?`. It is true for an image this plugin draws or is preparing, in a heading, a table or a line of its own. Replace the `images` queries of snacks after `setup`:

```lua
vim.treesitter.query.set('markdown_inline', 'images', [[
((image
  [
    (link_destination) @image.src
    (image_description (shortcut_link ((link_text) @image.src)))
  ]
  (#gsub! @image.src "|.*" "")
  (#gsub! @image.src "^<" "")
  (#gsub! @image.src ">$" "")
) @image
  (#not-scaled-markdown-inlaid? @image))
]])
```

The `html` query, for `<img>`, takes the same last line in each of its patterns. Math and Mermaid blocks have queries of their own in snacks, without this predicate: if it has the tools to draw them, use one plugin only.

## Size and position

- A picture keeps its own size and only shrinks to fit the window, or `max_width` when that is narrower. When several windows show the document, it fits the narrowest and shortest of them, since its size is shared.
- An `<img width="...">` sets its width at ten CSS pixels per column (GitHub's text column is about 890 pixels, close to 90 columns), or a percentage of the text width; without one, `height="..."` in pixels sets its height at the same scale.
- Inside an element with `align="center"`, such as `<p>`, `<div>` or `<h1>`, pictures, text and headings are centered in the text width (or `max_width`), as on GitHub. Each line of text is centered by itself; lists, quotes, tables and code blocks stay at the left.
- In a table, a picture is at most as wide as the table's width divided by its columns, and its row is as tall as its tallest picture.
- A line longer than the window has its text concealed so the picture takes its place; with `conceallevel=0` such a line keeps its label.

## Scrolling and the cursor

- Near a picture, `j`, `k`, `<Down>` and `<Up>` scroll it into and out of view a row at a time, where Neovim would jump by its whole height: the cursor waits on its line until the next one fits. `'scrolloff'` is lowered for the window while a picture leaves no room for it. A count, a macro and a key you have mapped yourself work as usual. `images.smooth_scroll = false` turns it off.
- A picture that is partly scrolled off shows the rows still on screen. With sixel, it is also cut into one strip per cell row for this, which costs about a fifth more memory than the picture alone.
- With sixel, like headings, a picture is sent again whenever it moves or Neovim writes over it, so large pictures cost more while scrolling. With the Kitty protocol it is sent once and moves with the text.
- A picture stays on its line when the cursor is there, whatever `reveal` says, and shows its source in insert and replace mode.
- While the cursor is on a picture, the cursor line band runs down all of its rows beside it, not only the first, so the band shows where the picture's keys work. It needs `'cursorline'` with the line shown (`'cursorlineopt'` other than `number`), and a picture as wide as the window leaves it no room.
- On the line of a still picture, `<CR>` opens its file with the system's viewer (`vim.ui.open`). `images.keys = { open = ... }` changes the key, and `false` turns it off. A picture inside a link, such as a badge, follows the link instead, as a click does on GitHub; see [Links](links.md).

## Full screen

- On the line of a picture, `f` shows it full screen, where the same key, `q` or `<Esc>` goes back. The key is mapped only while the cursor is on such a line, so it keeps its meaning everywhere else. `images.keys = { fullscreen = ... }` changes it, and `false` turns it off.
- In full screen a still picture starts fitted to the screen. `+` shows it a quarter larger and `-` a quarter smaller, back down to the fitted size; `h`, `j`, `k` and `l` move around a picture larger than the screen, eight columns or four rows a step, and a count takes several steps (`3+`, `5j`).
- The picture grows to four times the fitted size, or to one screen pixel for each of its own when that is more.
- A size shown for the first time takes a second or more to make, so until it is ready the same part of the size already on screen is shown stretched, which looks blocky for that moment. While a key repeats, the newest view that is ready is shown, and the views around the current one are made ahead.
- The keys are `images.keys.zoom_in`, `zoom_out`, `pan_left` and `pan_right`; `j` and `k` are fixed. A video keeps the size of the screen.

## Videos and animated images

They play on sixel terminals, in Kitty and in Ghostty 1.4 or newer. In an older Ghostty, and in Kitty or Ghostty inside tmux, they show their first frame, and `<CR>` opens the file with the system's viewer.

- An animated GIF or WebP plays, as on GitHub. A local `<video src="clip.mp4">` (MP4, M4V, MOV, WebM, MKV or OGV) shows its first frame and a play icon, and plays by itself when it has `autoplay`; `loop` makes it loop. `![alt](clip.mp4)` shows one too.
- Videos need ffmpeg (`videos.ffmpeg`), which reads only local files, as the container the extension names; a video that is not drawn shows the video icon and its file name.
- A video of any length plays, at `videos.frame_rate` frames a second (12 by default). On a computer that cannot convert it that fast, it waits for its next frames and then plays at a lower rate.
- Animated images keep their own speed and play at most 300 frames, as many as fit in 64 MB once converted. An animated image is read whole while it is converted, so one whose frames add up to more than 48 megapixels (100 frames of 800×600, about 1.1 GB while converting) stays still.
- On the line of a video or an animated image, `<CR>` plays and pauses it, and so does that key or `<Space>` in full screen. Full screen starts from the beginning. A paused picture keeps a play icon; a pause icon shows for a moment when it starts and when the cursor lands on it. `images.keys = { play = ... }` changes the key, and `false` turns it off.

### Sound

Videos are silent by default. `videos = { sound = { enabled = true } }` plays their sound with [mpv](https://mpv.io) (`videos.sound.command`), on Linux and macOS.

- Only a video you start with the play key, or open full screen, is heard. `autoplay` stays silent until you pause it and play it again, and `muted` is always silent.
- The frames follow the sound: a computer that cannot convert them in time skips some instead of falling behind.
- The sound pauses with the video, when it leaves the screen, when a window covers it, and under the popup menu or the command line. mpv is closed after ten seconds of pause and when Neovim exits.
- A video without a sound track, or whose sound cannot be played, plays silently as before.
- mpv runs without your mpv configuration and scripts, and reads only the local file.

### Memory and processor use

- A video is converted 12 frames at a time, in the background, a little ahead of where it plays, so a paused video or one off screen soon converts nothing. In WezTerm and with the Kitty protocol, one ffmpeg reads on through the whole video, waits while enough frames are ready, and is closed after ten seconds without a request.
- Its frames are kept up to about 64 MB: a video that fits loops from memory, and a longer one drops frames that have played and converts them again when it loops, which keeps several processor cores busy for as long as it plays.
- Playing sends one frame at a time, only while the picture is on screen, and only once the terminal has read the one before: a terminal that cannot draw them all shows fewer frames a second, at the same speed.
- With sixel, or a video played as JPEG, a picture that is scrolled partly off or covered by a window pauses, and one shown in two windows is sent for each; with the Kitty protocol it plays on, and is sent once. Both pause under the popup menu, the command line or a long message.
- Frames count toward the same 128 MB as the pictures, so many animations evict older pictures rather than add up; a picture on screen is never evicted for them, and an animated image that does not fit plays the frames that do.
- A frame of a 600 pixel wide video is 30 to 100 KB of sixel depending on how busy it is: two such videos measured about 830 KB a second, and busy ones can pass 2 MB a second. With the Kitty protocol frames are PNG, which is several times larger: a 1000 pixel wide video measured about 800 KB a frame, and the busiest ones played below 12 frames a second. In WezTerm, `videos.format = 'jpeg'` avoids that, see [WezTerm](terminals.md#wezterm). `images.animate = false` keeps every picture still.

## Files that change or fail

- A picture that changes on disk is drawn again by itself, and one that does not exist yet is drawn once it does.
- When ImageMagick or ffmpeg fails on a file, for example when the temporary directory is full, a warning names the file and the error, once per file until `:ScaledMarkdown refresh`.
