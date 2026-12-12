local gradient_decoration =
  require 'scaled_markdown.core.highlight.gradient_decoration'
local inline_code_highlight =
  require 'scaled_markdown.mods.inline_code.highlight'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

---@class inline_code_chunks
local inline_code_chunks = {}

---@param mod_config InlineCodeConfigProps
---@param column integer
---@param total_width integer
---@return string
function inline_code_chunks.group_at(mod_config, column, total_width)
  return gradient_decoration.group_at(
    inline_code_highlight.GROUPS.CODE_SPAN,
    mod_config,
    column,
    total_width
  )
end

---@param chunks [string, string][]
---@param text string
---@param first_column integer
---@param total_width integer
---@param mod_config InlineCodeConfigProps
---@return integer
function inline_code_chunks.append(
  chunks,
  text,
  first_column,
  total_width,
  mod_config
)
  local column = first_column
  for _, character in ipairs(utf8_text.split_characters(text)) do
    virtual_text_chunks.append(
      chunks,
      character,
      inline_code_chunks.group_at(mod_config, column, total_width)
    )
    column = column + utf8_text.display_width(character)
  end
  return column
end

---@param content string
---@param mod_config InlineCodeConfigProps
---@return [string, string][]
function inline_code_chunks.build(content, mod_config)
  local padding = mod_config.padding
  local total_width = utf8_text.display_width(content)
    + utf8_text.display_width(padding) * 2
  ---@type [string, string][]
  local chunks = {}
  local column =
    inline_code_chunks.append(chunks, padding, 0, total_width, mod_config)
  column =
    inline_code_chunks.append(chunks, content, column, total_width, mod_config)
  inline_code_chunks.append(chunks, padding, column, total_width, mod_config)
  return chunks
end

return inline_code_chunks
