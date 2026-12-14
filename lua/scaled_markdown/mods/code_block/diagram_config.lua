local language_config =
  require 'scaled_markdown.mods.code_block.language_config'

local ROOT_DIAGRAM_NAME = 'mods.code_block.diagram'
local DIAGRAM_NAME_FORMAT = 'mods.code_block.%s.%s.diagram'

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
  local code_block_config = mod_config --[[@as CodeBlockConfigProps]]
  if code_block_config.diagram ~= nil then
    validate_diagram(ROOT_DIAGRAM_NAME, code_block_config.diagram)
  end
  for language, language_props in pairs(code_block_config.languages or {}) do
    if language_props.diagram ~= nil then
      validate_diagram(
        DIAGRAM_NAME_FORMAT:format(language_config.CONTAINER, language),
        language_props.diagram
      )
    end
  end
end

return diagram_config
