local legacy_config = require 'scaled_markdown.mods.list.legacy_config'
local level_config = require 'scaled_markdown.mods.list.level_config'

---@type ModConfigSchemaProps
local LIST_CONFIG_SCHEMA = {
  axes = { { pattern = level_config.KEY_PATTERN } },
  migrate = legacy_config.migrate,
}

return LIST_CONFIG_SCHEMA
