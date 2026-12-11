local expect = require 'harness.assertions'
local ratex_output = require 'scaled_markdown.core.image.ratex_output'
local spec = require 'harness.spec'

local BAD_FORMULA = [[\badcommand{x}]]
local BAD_MESSAGE =
  [[Parse error: ParseError at position 0: Undefined control sequence: \badcommand]]

---@param lines string[]
---@return string
local function join(lines) return table.concat(lines, '\n') .. '\n' end

spec.describe('ratex_output', function()
  spec.it('reads which formula worked and why the others failed', function()
    local stdout = join {
      'OK     1 x^2',
      ('ERR    2 %s — %s'):format(BAD_FORMULA, BAD_MESSAGE),
      '',
      'Processed 2 formula(s), wrote 1 PNG(s), failed 1.',
    }
    expect.deep_equal(
      ratex_output.parse(stdout, { 'x^2', BAD_FORMULA }),
      { [1] = true, [2] = BAD_MESSAGE },
      'results'
    )
  end)

  spec.it(
    'keeps a dash that belongs to the formula out of the message',
    function()
      local formula = [[a — b \bad]]
      local stdout = join {
        ('ERR    1 %s — Undefined control sequence: \\bad'):format(formula),
      }
      expect.deep_equal(
        ratex_output.parse(stdout, { formula }),
        { [1] = 'Undefined control sequence: \\bad' },
        'results'
      )
    end
  )

  spec.it(
    'keeps what is not a result line as the reason',
    function()
      expect.equal(
        ratex_output.remainder(
          join { 'ERR    1 \\bad — Undefined', 'thread panicked at main.rs' }
        ),
        'thread panicked at main.rs',
        'remainder'
      )
    end
  )

  spec.it('reads nothing from output without result lines', function()
    expect.deep_equal(ratex_output.parse('', { 'x' }), {}, 'empty')
    expect.deep_equal(
      ratex_output.parse('error: bad option\n', { 'x' }),
      {},
      'usage error'
    )
  end)
end)
