---@alias TermProgramEnum 'Apple_Terminal'|'ghostty'|'iTerm.app'|'kitty'

---@class TermProgramEnumProps
---@field APPLE_TERMINAL TermProgramEnum
---@field GHOSTTY TermProgramEnum
---@field ITERM2 TermProgramEnum
---@field KITTY TermProgramEnum

---@type TermProgramEnumProps
local TERM_PROGRAM_ENUM = {
  APPLE_TERMINAL = 'Apple_Terminal',
  GHOSTTY = 'ghostty',
  ITERM2 = 'iTerm.app',
  KITTY = 'kitty',
}

return TERM_PROGRAM_ENUM
