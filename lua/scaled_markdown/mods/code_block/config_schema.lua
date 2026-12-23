local language_config =
  require 'scaled_markdown.mods.code_block.language_config'
local diagram_config = require 'scaled_markdown.mods.code_block.diagram_config'
local legacy_config = require 'scaled_markdown.mods.code_block.legacy_config'
local pan_keys_config =
  require 'scaled_markdown.mods.code_block.pan_keys_config'

---@type ModConfigSchemaProps
local CODE_BLOCK_CONFIG_SCHEMA = {
  axes = { { container = language_config.CONTAINER } },
  migrate = legacy_config.migrate,
  validate = function(mod_config)
    diagram_config.validate(mod_config)
    pan_keys_config.validate(mod_config)
  end,
}

return CODE_BLOCK_CONFIG_SCHEMA
