local legacy_config = require 'scaled_markdown.mods.quote.legacy_config'

local CALLOUT_TYPE_PATTERN = '^%u+$'

---@type ModConfigSchemaProps
local QUOTE_CONFIG_SCHEMA = {
  axes = { { pattern = CALLOUT_TYPE_PATTERN } },
  migrate = legacy_config.migrate,
}

return QUOTE_CONFIG_SCHEMA
