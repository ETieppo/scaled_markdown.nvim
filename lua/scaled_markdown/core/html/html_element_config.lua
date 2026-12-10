local config_toggle = require 'scaled_markdown.core.config.config_toggle'

---@class html_element_config
---@field CONTAINER string
---@field LINK_ELEMENT string
---@field IMAGE_ELEMENT string
---@field VIDEO_ELEMENT string
local html_element_config = {
  CONTAINER = 'elements',
  LINK_ELEMENT = 'a',
  IMAGE_ELEMENT = 'img',
  VIDEO_ELEMENT = 'video',
}

---@param mod_config HtmlRenderConfigProps
---@param element_name? string
---@return HtmlElementStyleProps
function html_element_config.resolve(mod_config, element_name)
  local elements = mod_config.elements or {}
  return element_name and elements[element_name] or mod_config
end

---@param mod_config HtmlRenderConfigProps
---@param element_name? string
---@return boolean
function html_element_config.is_enabled(mod_config, element_name)
  return config_toggle.is_enabled(
    html_element_config.resolve(mod_config, element_name)
  )
end

return html_element_config
