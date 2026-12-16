local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local html_entity_decoder =
  require 'scaled_markdown.core.html.html_entity_decoder'
local html_inline_tags = require 'scaled_markdown.core.html.html_inline_tags'
local html_picture_tag = require 'scaled_markdown.core.html.html_picture_tag'
local image_link = require 'scaled_markdown.core.image.image_link'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local text_edits = require 'scaled_markdown.core.text.text_edits'

local ENTITY_QUERY = [[
(entity_reference) @entity
(numeric_character_reference) @entity
]]
local HTML_PATTERN = '[<&]'
local LINE_BREAK_ELEMENT = 'br'
local LINE_BREAK_TEXT = ' '
local NO_TEXT = ''

---@class inline_plain_text
local inline_plain_text = {}

---@param tag HtmlTagProps
---@return string
local function visible_tag_text(tag)
  if html_picture_tag.is_picture(tag) then
    return html_picture_tag.label(tag)
  end
  return tag.name == LINE_BREAK_ELEMENT and LINE_BREAK_TEXT or NO_TEXT
end

---@return string
local function no_tag_text() return NO_TEXT end

---@param edits TextEditProps[]
---@param start_col integer
---@param end_col integer
---@param replacement string
local function add_edit(edits, start_col, end_col, replacement)
  edits[#edits + 1] = {
    start_index = start_col + 1,
    end_index = end_col,
    replacement = replacement,
  }
end

---@param edits TextEditProps[]
---@param node TSNode
---@param replacement string
local function add_node_edit(edits, node, replacement)
  local _, start_col, _, end_col = node:range()
  add_edit(edits, start_col, end_col, replacement)
end

---@param edits TextEditProps[]
---@param text string
---@param replace_tag fun(tag: HtmlTagProps): string
local function add_html_edits(edits, text, replace_tag)
  if not text:find(HTML_PATTERN) then return end
  local root = markdown_tree.inline_root(text)
  local tags = html_inline_tags.collect(root, text, function() return text end)
  for _, tag in ipairs(tags) do
    add_edit(edits, tag.start_col, tag.end_col, replace_tag(tag))
  end
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, ENTITY_QUERY)
  for _, node in query:iter_captures(root, text) do
    local reference = vim.treesitter.get_node_text(node, text)
    add_node_edit(edits, node, html_entity_decoder.decode(reference))
  end
end

---@param text string
---@param replace_tag fun(tag: HtmlTagProps): string
---@return TextEditProps[]
local function collect_edits(text, replace_tag)
  ---@type TextEditProps[]
  local edits = {}
  for _, range in ipairs(inline_markup.syntax_ranges(text)) do
    add_edit(edits, range.start_index - 1, range.end_index, NO_TEXT)
  end
  add_html_edits(edits, text, replace_tag)
  return edits
end

---@param text string
---@param edits TextEditProps[]
---@return string
local function apply(text, edits)
  ---@type string[]
  local parts = {}
  text_edits.apply(text, edits, function(piece) parts[#parts + 1] = piece end)
  return table.concat(parts)
end

---@param text string
---@return TextEditProps[]
function inline_plain_text.edits(text)
  return collect_edits(text, visible_tag_text)
end

---@param text string
---@return string
function inline_plain_text.read(text)
  return apply(text, inline_plain_text.edits(text))
end

---@param text string
---@return string
function inline_plain_text.without_images(text)
  local edits = collect_edits(text, no_tag_text)
  for _, image_node in ipairs(image_link.find_all(text)) do
    add_node_edit(edits, image_node, NO_TEXT)
  end
  return apply(text, edits)
end

return inline_plain_text
