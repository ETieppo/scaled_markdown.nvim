local config_migration = require 'scaled_markdown.core.config.config_migration'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'

---@class html_legacy_config
local html_legacy_config = {}

---@param user_config HtmlRenderConfigProps
---@return HtmlRenderConfigProps
function html_legacy_config.migrate(user_config)
  config_migration.move(user_config, 'link_icon', {
    html_element_config.CONTAINER,
    html_element_config.LINK_ELEMENT,
  }, 'icon')
  config_migration.move(user_config, 'image_icon', {
    html_element_config.CONTAINER,
    html_element_config.IMAGE_ELEMENT,
  }, 'icon')
  return user_config
end

return html_legacy_config
