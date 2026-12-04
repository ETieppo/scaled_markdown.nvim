local legacy_config = require 'scaled_markdown.mods.table.legacy_config'

---@type ModConfigSchemaProps
local TABLE_CONFIG_SCHEMA = {
  axes = {},
  migrate = legacy_config.migrate,
}

return TABLE_CONFIG_SCHEMA
