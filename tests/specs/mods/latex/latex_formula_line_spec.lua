local expect = require 'harness.assertions'
local latex_formula_line =
  require 'scaled_markdown.mods.latex.latex_formula_line'
local spec = require 'harness.spec'

spec.describe('latex_formula_line', function()
  spec.it(
    'joins the rows of a block into one line',
    function()
      expect.equal(
        latex_formula_line.build '\n  a + b\n  = c\n',
        'a + b = c',
        'line'
      )
    end
  )

  spec.it(
    'drops comments but keeps escaped percent signs',
    function()
      expect.equal(
        latex_formula_line.build 'x = 50\\% % half\n% whole row\ny',
        'x = 50\\% y',
        'line'
      )
    end
  )

  spec.it(
    'treats a percent sign after a line break as a comment',
    function()
      expect.equal(
        latex_formula_line.build 'a \\\\% note\nb',
        'a \\\\ b',
        'line'
      )
    end
  )

  spec.it('drops labels, which draw nothing', function()
    expect.equal(
      latex_formula_line.build 'a = b \\label{eq:one}\n\\labels + c',
      'a = b \\labels + c',
      'line'
    )
    expect.equal(latex_formula_line.build '\\label {eq} x', 'x', 'leading')
  end)

  spec.it(
    'builds nothing from a block of comments',
    function() expect.equal(latex_formula_line.build '% only\n  ', '', 'line') end
  )
end)
