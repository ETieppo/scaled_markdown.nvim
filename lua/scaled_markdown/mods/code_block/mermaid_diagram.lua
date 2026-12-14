local mermaid_generator =
  require 'scaled_markdown.mods.code_block.mermaid_generator'
local mermaid_theme = require 'scaled_markdown.mods.code_block.mermaid_theme'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local png_size = require 'scaled_markdown.core.image.png_size'

local SCALE = 2

---@class mermaid_diagram
local mermaid_diagram = {}

---@param source ImageSourceProps
---@return string?
local function resolve_width(source)
  local width = png_size.read(source.path)
  return width and tostring(number_rounding.round(width / SCALE)) or nil
end

---@param diagram CodeBlockDiagramProps
---@return DiagramRequestProps
function mermaid_diagram.request(diagram)
  local mermaid_config = mermaid_theme.encode()
  ---@type MermaidOptionsProps
  local options = {
    command = diagram.command --[[@as string]],
    puppeteer_config = diagram.puppeteer_config,
    mermaid_config = mermaid_config,
    scale = SCALE,
  }
  return {
    generator = mermaid_generator.GENERATOR,
    key_parts = { mermaid_config, tostring(SCALE) },
    options = options,
    resolve_width = resolve_width,
  }
end

return mermaid_diagram
