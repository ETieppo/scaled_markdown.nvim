local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local terminal_symbol_support =
  require 'scaled_markdown.core.terminal.terminal_symbol_support'

---@type table<string, string>
local SYMBOLS_BY_TERM_PROGRAM = {
  foot = 'octant+solid+half+quad+eighth',
  ['iTerm.app'] = 'sextant+solid+half+quad+eighth',
  Apple_Terminal = 'solid+half+quad+eighth',
}

---@type string?
local saved_term_program = nil

spec.describe('terminal_symbol_support', function()
  spec.before_each(function() saved_term_program = vim.env.TERM_PROGRAM end)

  spec.after_each(function() vim.env.TERM_PROGRAM = saved_term_program end)

  spec.it('picks the symbols each terminal can draw', function()
    for term_program, symbols in pairs(SYMBOLS_BY_TERM_PROGRAM) do
      vim.env.TERM_PROGRAM = term_program
      expect.equal(
        terminal_symbol_support.default_symbols(),
        symbols,
        term_program
      )
    end
  end)
end)
