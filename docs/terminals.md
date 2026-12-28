# Terminals

How the `graphics` renderer talks to the terminal. The [README](../README.md#terminal-support) lists which terminals draw what.

## Choosing the protocol

The plugin asks the terminal what it supports (XTVERSION and primary device attributes) and picks a protocol on its own:

- `kitty_placeholder`: images live in the text, so scrolling and splits stay smooth. Also works inside tmux. Videos and animated images play in Kitty and in Ghostty 1.4 or newer, which can replace the picture they already show; in an older Ghostty and inside tmux they show their first frame.
- `sixel`: images are drawn at screen positions after each redraw, and videos and animated images play. Also works inside tmux built with sixel support.

If detection gets it wrong, set `terminal.graphics_protocol` to `kitty_placeholder`, `sixel` or `none`. Sixel cannot scale images, so headings only line up with the text when the cell size is right. `:checkhealth scaled_markdown` shows the protocol in use and whether the cell size was measured.

## Sixel

With sixel, keep these limits in mind:

- the screen briefly redraws when headings move, for example while scrolling
- a heading is not drawn while it is partly off screen, under a floating window or the completion menu, or on the last screen rows
- the image edges are blended with the `Normal` background color, or with the terminal background when `Normal` has none
- iTerm2 paints the cells under an image with its own profile background, so the plugin uses that color there; headings only blend in when the iTerm2 profile background matches the colorscheme
- inside tmux, sixel needs a tmux built with sixel support (`tmux display -p '#{sixel_support}'` prints `1`) and a client terminal that tmux knows has the `sixel` feature
- xterm needs sixel turned on and enough color registers, for example `xterm -ti vt340 -xrm 'XTerm*numColorRegisters: 256'`

## WezTerm

WezTerm draws headings and pictures with sixel and plays videos as JPEG, through the iTerm2 image protocol, because it draws JPEG several times faster. The icon on such a video uses the Kitty graphics protocol. Inside tmux, or with `terminal.graphics_protocol = 'sixel'`, videos play in sixel there too.

A build of WezTerm that draws Kitty placeholders can use both: with `terminal.graphics_protocol = 'kitty_placeholder'` and `videos.format = 'jpeg'`, headings and pictures live in the text and videos play as JPEG. Such a video is drawn at its screen position, so it follows the rules of [sixel](#sixel) when it is scrolled partly off or covered, and while one is in view, playing or not, the whole screen is cleared and redrawn each time it moves, for example on each scroll. Until it first plays, it shows a still in sixel, with 256 colors. Without `videos.format`, videos are PNG there, which keeps every color exact but is several times larger and slower. `videos.format` changes nothing in other terminals or inside tmux.

## tmux

The `graphics` renderer also works inside tmux. With sixel terminals, the plugin hands the image to tmux, which keeps it in the pane and redraws it on its own; no tmux option is changed. tmux only remembers the last 20 images and counts each frame of an animation as one, so while something plays it forgets the others. With `set -g focus-events on` in `tmux.conf`, the plugin draws them again when you come back to the window. With Kitty and Ghostty (tmux 3.3 or newer), images are sent straight through the terminal connection, with no temporary files, so they work over SSH too. In that case the plugin:

- reads the outer terminal, its true color support and its cell size from the tmux client
- sets `allow-passthrough` to `all` (or `on` on tmux versions without `all`) on its own pane only, never globally, and puts the old value back when Neovim exits (turn this off with `terminal.allow_tmux_passthrough = false`)

The tmux client needs the `RGB` feature, because the image id travels in the text color. Most setups already have it. If `:checkhealth scaled_markdown` says it is missing, add this to `tmux.conf`:

```tmux
set -as terminal-features ',xterm*:RGB'
```
