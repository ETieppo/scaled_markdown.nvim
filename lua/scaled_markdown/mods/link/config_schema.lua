local legacy_config = require 'scaled_markdown.mods.link.legacy_config'

---@type ModConfigSchemaProps
local LINK_CONFIG_SCHEMA = {
  axes = { { keys = { 'autolink' } } },
  migrate = legacy_config.migrate,
}

return LINK_CONFIG_SCHEMA
