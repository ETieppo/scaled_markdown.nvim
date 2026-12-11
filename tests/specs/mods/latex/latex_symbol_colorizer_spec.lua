local expect = require 'harness.assertions'
local latex_symbol_colorizer =
  require 'scaled_markdown.mods.latex.latex_symbol_colorizer'
local spec = require 'harness.spec'

---@type LatexPictureColorsProps
local COLORS = {
  base = '#b',
  by_class = {
    number = '#n',
    operator = '#o',
    relation = '#r',
    greek = '#g',
    large_operator = '#l',
    ['function'] = '#f',
    delimiter = '#d',
  },
}

---@param formula string
---@param is_display? boolean
---@return string?
local function colorize(formula, is_display)
  return latex_symbol_colorizer.colorize(formula, COLORS, is_display ~= false)
end

spec.describe('latex_symbol_colorizer', function()
  spec.it(
    'keeps the spacing of operators and relations',
    function()
      expect.equal(
        colorize 'a + b = c',
        [[a \mathbin{\textcolor{#o}{+}} b \mathrel{\textcolor{#r}{=}} c]],
        'colored'
      )
    end
  )

  spec.it(
    'braces a colored script',
    function() expect.equal(colorize 'x^2', [[x^{\textcolor{#n}{2}}]], 'script') end
  )

  spec.it('keeps the scripts of a colored symbol inside its color', function()
    expect.equal(
      colorize [[\alpha_{10} \leq \beta]],
      [[\textcolor{#g}{\alpha_{\textcolor{#b}{{\textcolor{#n}{10}}}}} \mathrel{\textcolor{#r}{\leq}} \textcolor{#g}{\beta}]],
      'greek letter'
    )
    expect.equal(
      colorize '(a)^2',
      [[\mathopen{\textcolor{#d}{(}}a\mathclose{\textcolor{#d}{)^{\textcolor{#b}{{\textcolor{#n}{2}}}}}}]],
      'closing delimiter'
    )
  end)

  spec.it(
    'braces each bare argument of a command',
    function()
      expect.equal(
        colorize [[\frac12]],
        [[\frac{\textcolor{#n}{1}}{\textcolor{#n}{2}}]],
        'bare arguments'
      )
    end
  )

  spec.it(
    'keeps limits above and below a display operator',
    function()
      expect.equal(
        colorize [[\sum_{i=1}^{n} i]],
        [[\mathop{\textcolor{#l}{\sum}}\limits_{i\mathrel{\textcolor{#r}{=}}\textcolor{#n}{1}}^{n} i]],
        'limits'
      )
    end
  )

  spec.it('keeps scripts beside an operator in text style', function()
    expect.equal(
      colorize([[\sum_{i} i]], false),
      [[\mathop{\textcolor{#l}{\sum_{\textcolor{#b}{{i}}}}}\nolimits i]],
      'inline formula'
    )
    expect.equal(
      colorize [[\frac{\sum_i i}{2}]],
      [[\frac{\mathop{\textcolor{#l}{\sum_{\textcolor{#b}{i}}}}\nolimits i}{\textcolor{#n}{2}}]],
      'inside a fraction'
    )
  end)

  spec.it(
    'keeps the scripts of an integral inside its colored box',
    function()
      expect.equal(
        colorize [[\int_0^1 x]],
        [[\mathop{\textcolor{#l}{\int_{\textcolor{#b}{{\textcolor{#n}{0}}}}^{\textcolor{#b}{{\textcolor{#n}{1}}}}}}\nolimits x]],
        'integral'
      )
    end
  )

  spec.it(
    'colors function names only in display style',
    function()
      expect.equal(
        colorize [[\sin x + \frac{\sin x}{2}]],
        [[\mathop{\textcolor{#f}{\sin}}\nolimits x \mathbin{\textcolor{#o}{+}} \frac{\sin x}{\textcolor{#n}{2}}]],
        'functions'
      )
    end
  )

  spec.it('leaves delimiters, text and specifications as they are', function()
    expect.is_nil(colorize [[\left( \text{if 1} \right)]], 'delimiters')
    expect.equal(
      colorize [[\begin{array}{c|c} 1 \end{array}]],
      [[\begin{array}{c|c} \textcolor{#n}{1} \end{array}]],
      'array specification'
    )
    expect.equal(
      colorize [[\sqrt[3]{8}]],
      [[\sqrt[3]{\textcolor{#n}{8}}]],
      'optional argument'
    )
    expect.equal(
      colorize [[a \not= 1]],
      [[a \not= \textcolor{#n}{1}]],
      'negated relation'
    )
  end)

  spec.it('leaves symbols whose layout depends on their box alone', function()
    expect.is_nil(colorize [[\mathbf{1}_A]], 'font command')
    expect.is_nil(colorize [[\overset{!}{=}]], 'stacked relation')
    expect.equal(
      colorize [[1 \cdots 2]],
      [[\textcolor{#n}{1} \cdots \textcolor{#n}{2}]],
      'dots'
    )
  end)

  spec.it('colors nothing when no symbol has a color of its own', function()
    expect.is_nil(colorize 'x y', 'letters')
    expect.is_nil(
      latex_symbol_colorizer.colorize(
        'x + 1',
        { base = '#b', by_class = {} },
        true
      ),
      'one color'
    )
  end)

  spec.it(
    'colors a formula that ends where a script is still to come',
    function()
      expect.equal(
        colorize '2^',
        [[\textcolor{#n}{2^{\textcolor{#b}{}}}]],
        'number'
      )
      expect.equal(
        colorize [[\pi_]],
        [[\textcolor{#g}{\pi_{\textcolor{#b}{}}}]],
        'greek letter'
      )
      expect.equal(
        colorize(')^ ', false),
        [[\mathclose{\textcolor{#d}{)^ {\textcolor{#b}{}}}}]],
        'closing delimiter'
      )
    end
  )

  spec.it(
    'leaves the parameters of a command definition alone',
    function()
      expect.equal(
        colorize [[\def\half#1{#1 + 2}]],
        [[\def\half#1{#1 \mathbin{\textcolor{#o}{+}} \textcolor{#n}{2}}]],
        'parameter'
      )
    end
  )

  spec.it('leaves what a command reads in its own way alone', function()
    expect.equal(
      colorize [[\ce{H2O} + 1]],
      [[\ce{H2O} \mathbin{\textcolor{#o}{+}} \textcolor{#n}{1}]],
      'chemistry'
    )
    expect.equal(
      colorize [[\textcolor{red}{a+1} = 2]],
      [[\textcolor{red}{a+1} \mathrel{\textcolor{#r}{=}} \textcolor{#n}{2}]],
      'a color the formula sets itself'
    )
    expect.equal(
      colorize [[\sqrt [3]{x} + 1]],
      [[\sqrt [3]{x} \mathbin{\textcolor{#o}{+}} \textcolor{#n}{1}]],
      'an optional argument after a space'
    )
  end)

  spec.it('keeps operators beside their scripts inside any fraction', function()
    for _, command in ipairs { 'dfrac', 'cfrac', 'dbinom' } do
      expect.equal(
        colorize(([[\%s{\sum_i x}{n}]]):format(command)),
        ([[\%s{\mathop{\textcolor{#l}{\sum_{\textcolor{#b}{i}}}}\nolimits x}{n}]]):format(
          command
        ),
        command
      )
    end
    expect.equal(
      colorize [[\xrightarrow{\sum_i x} y]],
      [[\xrightarrow{\mathop{\textcolor{#l}{\sum_{\textcolor{#b}{i}}}}\nolimits x} y]],
      'label of an arrow'
    )
  end)
end)
