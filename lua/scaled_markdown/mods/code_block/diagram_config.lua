local language_config =
  require 'scaled_markdown.mods.code_block.language_config'

local DIAGRAM_NAME_FORMAT = '%s.diagram'

---@class code_block_diagram_config
local diagram_config = {}

---@param name string
---@param diagram any
local function validate_diagram(name, diagram)
  vim.validate(name, diagram, 'table')
  vim.validate(name .. '.enabled', diagram.enabled, 'boolean', true)
  vim.validate(name .. '.command', diagram.command, 'string', true)
  vim.validate(
    name .. '.puppeteer_config',
    diagram.puppeteer_config,
    'string',
    true
  )
end

---@param mod_config ModConfigProps
function diagram_config.validate(mod_config)
  language_config.visit_all(
    mod_config --[[@as CodeBlockConfigProps]],
    function(name, language_props)
      if language_props.diagram == nil then return end
      validate_diagram(DIAGRAM_NAME_FORMAT:format(name), language_props.diagram)
    end
  )
end

return diagram_config
