# Math and diagrams, by eye

Open this in a sixel terminal with RaTeX and mermaid-cli installed, turn the
rendering on, and compare each part with the line that says what to expect.
Nothing here is read by the specs.

## Diagrams

### 1. A small diagram

One picture, about eight rows, with this sentence straight above it and the next
heading straight below. No source, no fence, no text under the picture.

```mermaid
flowchart LR
    A[Read] --> B{Valid?}
    B -->|yes| C[Store]
    B -->|no| D[Reject]
    C --> E([Done])
```

### 2. Text right after the fence

The line after the diagram has no blank line before it and must sit under the
picture, not inside it.

```mermaid
flowchart LR
    A[One] --> B[Two] --> C[Three]
```
This line comes straight after the closing fence.

### 3. A diagram taller than the window

Its text is the size of the text around it. It comes in slices, one below the
other with no gap and no seam, and the cursor stops on each. `f` shows the whole
diagram on one screen. The paragraph after it starts under the last box.

```mermaid
flowchart TD
    S01[Collect the input] --> S02[Check the format]
    S02 --> S03{Is it complete?}
    S03 -->|no| S04[Ask for the missing parts]
    S04 --> S02
    S03 -->|yes| S05[Split it into batches]
    S05 --> S06[Clean each batch]
    S06 --> S07[Find the duplicates]
    S07 --> S08{Any left?}
    S08 -->|yes| S09[Merge them]
    S09 --> S07
    S08 -->|no| S10[Sort by date]
    S10 --> S11[Group by owner]
    S11 --> S12[Compute the totals]
    S12 --> S13[Compare with last month]
    S13 --> S14{Within limits?}
    S14 -->|no| S15[Flag for review]
    S14 -->|yes| S16[Write the report]
    S15 --> S16
    S16 --> S17[Send it out]
    S17 --> S18([Archive])
```

This paragraph follows the tall diagram. Scroll past the diagram with `j` and
`k`, with `<C-e>` and `<C-y>`, and with the mouse wheel.

### 4. A diagram wider than the text

A little wider: it starts fitted to the text width, so all of it shows. On its
line, `+` shows it larger, up to its own size, and `-` smaller again.

```mermaid
flowchart LR
    F01[Request arrives] --> F02[Check the token] --> F03[Load the profile]
    F03 --> F04[Read the settings] --> F05[Build the query] --> F06[Run the query]
    F06 --> F07[Send the reply]
```

Much wider: fitted, it would be smaller than two fifths of its size and its
text too small to read, so it keeps its size (in a text width under about 120
columns). Its right edge fades, `l` and `h` move it, and a count moves it
further (`3l`). `-` shows it smaller, down to the fitted size.

```mermaid
flowchart LR
    W01[Request arrives] --> W02[Check the token] --> W03[Load the profile]
    W03 --> W04[Read the settings] --> W05[Build the query] --> W06[Run the query]
    W06 --> W07[Join the results] --> W08[Apply the filters] --> W09[Sort the rows]
    W09 --> W10[Render the page] --> W11[Compress it] --> W12[Encrypt it]
    W12 --> W13[Write the log] --> W14[Count the bytes] --> W15[Close the stream]
    W15 --> W16[Send the reply]
```

### 5. A state diagram with notes

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Running: start
    Running --> Paused: pause
    Paused --> Running: resume
    Running --> Idle: stop

    note right of Running
        work happens here
    end note
```

### 6. In a list and in a quote

- The diagram is indented under this item and lines up with its text:

  ```mermaid
  flowchart LR
      A[In a list] --> B[Still aligned]
  ```

- The next item starts under the picture.

> The quote's bar runs down the left of this diagram:
>
> ```mermaid
> flowchart LR
>     A[In a quote] --> B[Bar on the left]
> ```

### 7. A diagram that does not parse

It stays a code block, with Mermaid's error as a diagnostic on its first line.

```mermaid
flowchart LR
    A[Open --> B
```

## Math

### 8. Display math

One picture each, the size of the text, with the symbols in their colors.

$$
\frac{\partial L}{\partial w} = \sum_{i=1}^{n} \left(y_i - \hat{y}_i\right) x_i + \lambda w
$$

$$\int_{0}^{\infty} e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}$$

$$
\begin{aligned}
a &= b + c \\
d &= e - f
\end{aligned}
$$

$$
f(x) = \begin{cases} 1 & x > 0 \\ 0 & \text{otherwise} \end{cases}
\label{eq:step}
$$

### 9. A math code block and math between backticks

The block is display math, as on GitHub, with no box around it:

```math
\mathbb{E}_{x \sim p}\left[\log q(x)\right] \le \log \mathbb{E}_{x \sim p}\left[q(x)\right]
```

This sentence has $`x^2 + y^2`$ in it, drawn without the backticks.

### 10. A formula that is all of a list item

Each is a picture, and each keeps its bullet, number or checkbox.

- $$E = mc^2$$
- $a^2 + b^2 = c^2$
1. $$\sum_{k=1}^{n} k = \frac{n(n+1)}{2}$$
- [ ] $\sqrt{2} \approx 1.414$
- $$
  x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}
  $$
- The item after the formulas.

### 11. In a quote

> The bar stays on the left of the formula:
>
> $$
> \nabla \cdot \mathbf{E} = \frac{\rho}{\varepsilon_0}
> $$

### 12. A formula wider than the text

It keeps its size and shows its left part. On its line, `l` and `h` move it,
and `-` shows it smaller, down to all of it.

$$
L(\theta) = \frac{1}{N}\sum_{i=1}^{N}\left(y_i - \hat{y}_i\right)^2 + \lambda_1 \sum_{j=1}^{p} |\theta_j| + \lambda_2 \sum_{j=1}^{p} \theta_j^2 + \frac{\partial L}{\partial w} + \int_{0}^{\infty} e^{-x^2}\,dx + \prod_{k=1}^{K} \left(1 + \frac{a_k}{b_k}\right) + \alpha\beta\gamma\delta + \mathbb{E}_{x \sim p}\left[\log q(x)\right] + \sum_{m=1}^{M} \frac{c_m}{d_m + e_m} + \left(\frac{u + v}{w - z}\right)^{2} + \sqrt{\frac{a^2 + b^2}{c^2 + d^2}} = 0
$$

### 13. A formula that does not parse

Its source shows in the error color, with RaTeX's message as a diagnostic.

$$
\frac{a}{b
$$

### 14. Math in a sentence, a table and a heading

Each formula is a picture on the baseline of its text, as on GitHub: a sentence
with $e^{i\pi} + 1 = 0$, one after **bold** and `code` with $\frac{a}{b}$, and
display math that shares its line with other text: $$x^2$$. Prices are not math:
$5 and $10.

| In a table | Value |
| --- | --- |
| $x^2$ | $\alpha + \beta$ |
| Text around $\sqrt{x}$ it | `$not math$` |

## A heading with $E = mc^2$ in it

The formula above has the size and the color of the heading. In insert mode the
source of a line shows, dollar signs included.
