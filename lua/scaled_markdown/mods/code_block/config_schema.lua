local language_config =
  require 'scaled_markdown.mods.code_block.language_config'
local legacy_config = require 'scaled_markdown.mods.code_block.legacy_config'

---@type ModConfigSchemaProps
local CODE_BLOCK_CONFIG_SCHEMA = {
  axes = { { container = language_config.CONTAINER } },
  migrate = legacy_config.migrate,
}

return CODE_BLOCK_CONFIG_SCHEMA
