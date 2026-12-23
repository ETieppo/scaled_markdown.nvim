local LANGUAGE_ICONS = require 'scaled_markdown.mods.code_block.language_icons'
local language_config =
  require 'scaled_markdown.mods.code_block.language_config'

local UNKNOWN_LANGUAGE_ICON = '\u{F121} '
local DIAGRAM_COMMAND = 'mmdc'

---@type CodeBlockConfigProps
local DEFAULT_CODE_BLOCK_CONFIG = {
  min_width = 40,
  horizontal_padding = 1,
  keys = {
    pan_left = 'zh',
    pan_right = 'zl',
  },
  diagram = {
    enabled = true,
    command = DIAGRAM_COMMAND,
  },
  languages = vim.tbl_extend(
    'force',
    vim.tbl_map(
      ---@param icon string
      ---@return CodeBlockLanguageProps
      function(icon) return { icon = icon } end,
      LANGUAGE_ICONS
    ),
    {
      [language_config.UNKNOWN_LANGUAGE] = {
        icon = UNKNOWN_LANGUAGE_ICON,
      },
    }
  ),
}

return DEFAULT_CODE_BLOCK_CONFIG
