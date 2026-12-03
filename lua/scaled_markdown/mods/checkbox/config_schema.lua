local legacy_config = require 'scaled_markdown.mods.checkbox.legacy_config'

---@type ModConfigSchemaProps
local CHECKBOX_CONFIG_SCHEMA = {
  axes = { { keys = { 'checked', 'unchecked' } } },
  migrate = legacy_config.migrate,
}

return CHECKBOX_CONFIG_SCHEMA
