local TERM_PROGRAM_ENUM = require 'scaled_markdown.core.enums.term_program_enum'
local SELF_DRAWN_SYMBOLS = 'octant+solid+half+quad+eighth'
local FONT_DRAWN_SYMBOLS = 'solid+half+quad+eighth'
local SEXTANT_DRAWN_SYMBOLS = 'sextant+solid+half+quad+eighth'
---@type table<string, string>
local SYMBOLS_BY_TERM_PROGRAM = {
  [TERM_PROGRAM_ENUM.APPLE_TERMINAL] = FONT_DRAWN_SYMBOLS,
  [TERM_PROGRAM_ENUM.ITERM2] = SEXTANT_DRAWN_SYMBOLS,
}

---@class terminal_symbol_support
local terminal_symbol_support = {}

---@return string
function terminal_symbol_support.default_symbols()
  return SYMBOLS_BY_TERM_PROGRAM[vim.env.TERM_PROGRAM or '']
    or SELF_DRAWN_SYMBOLS
end

return terminal_symbol_support
