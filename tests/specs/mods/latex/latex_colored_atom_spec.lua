local expect = require 'harness.assertions'
local latex_colored_atom =
  require 'scaled_markdown.mods.latex.latex_colored_atom'
local spec = require 'harness.spec'

local COLOR = '#ff5555'

---@param atom LatexColoredAtomProps
---@param source string
---@return string
local function build(atom, source)
  local opening, closing = latex_colored_atom.wrap(atom)
  return opening .. source .. closing
end

spec.describe('latex_colored_atom', function()
  spec.it(
    'colors an ordinary symbol',
    function()
      expect.equal(
        build(
          { kind = 'ordinary', color = COLOR, is_argument = false },
          '\\alpha'
        ),
        '\\textcolor{#ff5555}{\\alpha}',
        'ordinary'
      )
    end
  )

  spec.it('keeps the spacing class of operators and relations', function()
    expect.equal(
      build({ kind = 'binary', color = COLOR, is_argument = false }, '+'),
      '\\mathbin{\\textcolor{#ff5555}{+}}',
      'binary'
    )
    expect.equal(
      build({ kind = 'relation', color = COLOR, is_argument = false }, '='),
      '\\mathrel{\\textcolor{#ff5555}{=}}',
      'relation'
    )
    expect.equal(
      build({ kind = 'opening', color = COLOR, is_argument = false }, '('),
      '\\mathopen{\\textcolor{#ff5555}{(}}',
      'opening'
    )
  end)

  spec.it('keeps limits where the operator had them', function()
    expect.equal(
      build({
        kind = 'operator',
        color = COLOR,
        is_argument = false,
        limits = true,
      }, '\\sum'),
      '\\mathop{\\textcolor{#ff5555}{\\sum}}\\limits',
      'limits'
    )
    expect.equal(
      build({
        kind = 'operator',
        color = COLOR,
        is_argument = false,
        limits = false,
      }, '\\int'),
      '\\mathop{\\textcolor{#ff5555}{\\int}}\\nolimits',
      'no limits'
    )
  end)

  spec.it(
    'braces a symbol that is the argument of a script',
    function()
      expect.equal(
        build({ kind = 'ordinary', color = COLOR, is_argument = true }, '2'),
        '{\\textcolor{#ff5555}{2}}',
        'argument'
      )
    end
  )

  spec.it('colors script arguments in their own color', function()
    local opening, closing = latex_colored_atom.wrap_script '#ffffff'
    expect.equal(
      opening .. 'S' .. closing,
      '{\\textcolor{#ffffff}{S}}',
      'script'
    )
  end)
end)
