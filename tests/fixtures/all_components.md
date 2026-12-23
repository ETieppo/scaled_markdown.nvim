---
title: All Components
---

# Primary Heading

## Secondary Heading

### Third Level Heading

#### Fourth Level Heading

##### Fifth Level Heading

###### Sixth Level Heading
Setext Heading
==============

Second Setext Heading
---------------------

Plain paragraph with **strong text**, *emphasis*, ~~strikethrough~~, `inline code` and $e^{i\pi} + 1 = 0$.

A [labeled link](https://neovim.io) and an autolink <https://example.com>.

![Image description](./image.png)

A [reference link][reference] target.

[reference]: https://neovim.io "Reference Title"

    indented code line
    second indented line
> A quote line
> spanning two lines

> [!NOTE]
> A callout block

- First bullet
  - Nested bullet
    - Deep nested bullet
+ Plus bullet
* Star bullet

1. Ordered item
2. Another ordered item

- [ ] Pending task
- [x] Finished task

```lua
local greeting = "hello"
print(greeting)
```

| Name | Value | Notes |
| :--- | :---: | ----: |
| alpha | 1 | first |
| beta | `22` | second `row` |

```rust
fn main(){
    println!("hi there")
}
```

---

<div>html block</div>

Press <kbd>Ctrl</kbd> for <b>inline html</b>.

## Text

***Bold and italic***, **bold with *italic* inside**, _underscores_ and __more underscores__.
A hard break ends this line with a backslash,\
and escapes keep \*asterisks\*, \_underscores\_ and \`backticks\` as text.

Entities: &amp; &lt; &copy; &rarr;. Code with a backtick: ``a ` b``.

## A heading with **bold**, `code` and a [link](https://neovim.io)

## A heading with $E = mc^2$ and <kbd>K</kbd>

## A heading with an image ![Logo](../../assets/contributors/ETieppo.svg)

## Links

An [anchor](#primary-heading), a [file](../../README.md), a [file with an anchor](../../docs/mods.md#tables) and an email <hello@example.com>.

A [collapsed reference][], a [shortcut reference] and a [link with a title](https://neovim.io "Neovim").

[collapsed reference]: ../../docs/links.md
[shortcut reference]: <https://example.com> 'Single quoted title'

## Images

An image ![in a sentence](../../assets/pictures.png) keeps its label, and so does a remote one:

![Remote image](https://example.com/remote.png)

![A picture alone on its line](../../assets/pictures.png)

![An animated picture](../../assets/latex_wide.gif)

[![A picture inside a link](../../assets/headings.png)](https://neovim.io)

![Only in the dark theme](../../assets/code_block.png#gh-dark-mode-only)
![Only in the light theme](../../assets/tables.png#gh-light-mode-only)

<img src="../../assets/colors.png" alt="An image with a width" width="300">

<video src="missing_clip.mp4" title="A video"></video>

## Lists

- First level
  - Second level
    - Third level
      - Fourth level
        - Fifth level starts the icons again

1) Ordered with a parenthesis
2) Second item
   1. Nested ordered item
   - Nested bullet

- An item with a second paragraph

  that lines up with its text.
- An item with code:

  ```sh
  echo "inside a list"
  ```

- [ ] Pending parent
  - [x] Finished child
  - [ ] Pending child with **bold** and a [link](https://neovim.io)

1. [x] Ordered finished task

## Quotes and callouts

> First level
>
> > Second level
> >
> > > Third level

> A quote with **bold**, `code` and a list:
>
> - One
> - Two
>
> ```lua
> print 'inside a quote'
> ```

> [!TIP]
> A tip.

> [!IMPORTANT]
> Something important.

> [!WARNING]
> A warning.

> [!CAUTION]
> A caution.

> [!SUCCESS]
> An Obsidian callout.

## Code blocks

```
no language
```

```python
def greet(name: str) -> str:
    return f"hello {name}"
```

```unknown_language
a language without an icon of its own
```

~~~json
{ "fence": "tildes" }
~~~

```lua
local wide_line = 'a line much wider than the window, to see what the box does with text that does not fit between its borders and has to go on past the right side of it'
```

```
```

```mermaid
flowchart LR
    A[Read] --> B{Valid?}
    B -->|yes| C[Store]
    B -->|no| D[Reject]
```

## Math

Inline $\alpha + \beta \le \gamma$, a fraction $\frac{a}{b}$, math between backticks $`x^2 + y^2`$ and prices of $5 and $10.

$$
\frac{\partial L}{\partial w} = \sum_{i=1}^{n} \left(y_i - \hat{y}_i\right) x_i
$$

$$
A = \begin{pmatrix} 1 & 0 \\ 0 & 1 \end{pmatrix}
$$

- $$E = mc^2$$

```math
f(x) = \begin{cases} 1 & x > 0 \\ 0 & \text{otherwise} \end{cases}
```

## Tables

| Math | Picture | Escapes |
| :--- | :---: | ---: |
| $x^2 + y^2$ | ![Picture in a cell](../../assets/tables.png) | a \| b |
| Text and $\sqrt{x}$ | text ![and an image](../../assets/tables.png) | \*literal\* |
| <https://example.com> | ***both*** | `a \| b` |

| Short | A cell that wraps |
| --- | --- |
| one | A long cell with **bold words that wrap**, a [link in the middle of it](https://example.com/a/very/long/address) and `code`, wide enough to need more than one line in most windows |
| 漢字 | Wide characters keep the borders aligned |

## Thematic breaks

***

___

## HTML

Styles: <b>bold</b>, <i>italic</i>, <u>underlined</u>, <s>struck</s>, <mark>marked</mark>, <code>code</code>, <small>small</small>, H<sub>2</sub>O, x<sup>2</sup> and <a href="https://neovim.io">a link</a>.<br>After a line break. <!-- An inline comment -->

<!-- A comment block -->

<div align="center">

**Centered** text

<img src="../../assets/colors.png" alt="A centered image" width="200">

</div>

<details>
<summary>A summary</summary>
The details.
</details>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../../assets/code_block.png">
  <img src="../../assets/tables.png" alt="A picture for each theme">
</picture>

## Table with inline styles

Outside a table: **bold**, *italic*, ~~struck~~, [a link](https://example.com).

| Inside a table | Stack | Notes |
| --- | --- | --- |
| **bold** | *italic* and ~~struck~~ | [a link](https://example.com) |
| **[bold link](https://example.com)** | `code` | plain |

The cursor is on this line.
