---@alias TerminalNameEnum 'ghostty'|'kitty'|'wezterm'

---@class TerminalNameEnumProps
---@field GHOSTTY TerminalNameEnum
---@field KITTY TerminalNameEnum
---@field WEZTERM TerminalNameEnum

---@type TerminalNameEnumProps
local TERMINAL_NAME_ENUM = {
  GHOSTTY = 'ghostty',
  KITTY = 'kitty',
  WEZTERM = 'wezterm',
}

return TERMINAL_NAME_ENUM
