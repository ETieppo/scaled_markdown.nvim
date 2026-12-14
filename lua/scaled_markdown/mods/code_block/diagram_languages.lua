local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local mermaid_diagram =
  require 'scaled_markdown.mods.code_block.mermaid_diagram'

---@class DiagramRequestProps
---@field generator PictureGeneratorProps
---@field key_parts string[]
---@field options table<string, any>
---@field resolve_width fun(source: ImageSourceProps): string?

---@type table<string, fun(diagram: CodeBlockDiagramProps): DiagramRequestProps>
local REQUEST_BUILDER_BY_LANGUAGE = {
  mermaid = mermaid_diagram.request,
}

---@class diagram_languages
local diagram_languages = {}

---@param language? string
---@param diagram? CodeBlockDiagramProps
---@return DiagramRequestProps?
function diagram_languages.request(language, diagram)
  if not language then return nil end
  local build = REQUEST_BUILDER_BY_LANGUAGE[language:lower()]
  if
    not build
    or not diagram
    or diagram.enabled == false
    or not diagram.command
    or not executable_lookup.exists_cached(diagram.command)
  then
    return nil
  end
  return build(diagram)
end

---@return string[]
function diagram_languages.names()
  local names = vim.tbl_keys(REQUEST_BUILDER_BY_LANGUAGE)
  table.sort(names)
  return names
end

return diagram_languages
