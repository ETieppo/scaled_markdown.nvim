local DEFAULT_CODE_BLOCK_CONFIG =
  require 'scaled_markdown.mods.code_block.default_config'
local keys_validation = require 'scaled_markdown.core.config.keys_validation'
local language_config =
  require 'scaled_markdown.mods.code_block.language_config'

local KEYS_NAME_FORMAT = '%s.keys'

---@class code_block_pan_keys_config
local pan_keys_config = {}

---@param mod_config ModConfigProps
function pan_keys_config.validate(mod_config)
  language_config.visit_all(
    mod_config --[[@as CodeBlockConfigProps]],
    function(name, language_props)
      keys_validation.validate(
        KEYS_NAME_FORMAT:format(name),
        language_props.keys --[[@as table<string, string|false>]],
        DEFAULT_CODE_BLOCK_CONFIG.keys --[[@as table<string, string|false>]]
      )
    end
  )
end

return pan_keys_config
