local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_legacy_config =
  require 'scaled_markdown.core.html.html_legacy_config'

---@type ModConfigSchemaProps
local HTML_CONFIG_SCHEMA = {
  axes = { { container = html_element_config.CONTAINER } },
  migrate = html_legacy_config.migrate,
}

return HTML_CONFIG_SCHEMA
