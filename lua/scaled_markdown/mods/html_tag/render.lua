local buffer_line = require 'scaled_markdown.core.buffer.buffer_line'
local html_element_renderer =
  require 'scaled_markdown.core.html.html_element_renderer'
local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'
local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local html_tag_parser = require 'scaled_markdown.core.html.html_tag_parser'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'

local HTML_TAG_QUERY = '(html_tag) @html_tag'
local CODE_SPAN_QUERY = '(code_span) @code_span'

---@alias HtmlTagContextProps RenderContextProps<HtmlTagConfigProps>

---@class html_tag_render
local html_tag_render = {}

---@param node TSNode
---@param buf integer
---@return HtmlTagProps[]
local function collect_tags(node, buf)
  ---@type HtmlTagProps[]
  local tags = {}
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, HTML_TAG_QUERY)
  for _, tag_node in query:iter_captures(node, buf) do
    local start_row, start_col, end_row, end_col = tag_node:range()
    tags[#tags + 1] = html_tag_parser.parse(
      vim.treesitter.get_node_text(tag_node, buf),
      start_row,
      start_col,
      end_row,
      end_col
    )
  end
  return tags
end

---@param node TSNode
---@param buf integer
---@param row integer
---@param col integer
---@return boolean
local function is_in_code_span(node, buf, row, col)
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, CODE_SPAN_QUERY)
  for _, code_span in query:iter_captures(node, buf, row, row + 1) do
    if vim.treesitter.is_in_node_range(code_span, row, col) then return true end
  end
  return false
end

---@param tags HtmlTagProps[]
---@param name string
---@return HtmlTagProps?
local function find_unclosed(tags, name)
  ---@type HtmlTagProps[]
  local open_tags = {}
  for _, tag in ipairs(tags) do
    if tag.name == name and tag.kind == HTML_TAG_KIND_ENUM.OPENING then
      open_tags[#open_tags + 1] = tag
    elseif tag.name == name and tag.kind == HTML_TAG_KIND_ENUM.CLOSING then
      open_tags[#open_tags] = nil
    end
  end
  return open_tags[#open_tags]
end

---@param line string
---@param col integer
---@return boolean
local function is_escaped(line, col)
  local backslashes = line:sub(1, col):match '\\*$'
  return #backslashes % 2 == 1
end

---@param node TSNode
---@param buf integer
---@param line string
---@param closing_tag HtmlTagProps
---@return HtmlTagProps?
local function find_paired_opening(node, buf, line, closing_tag)
  local row = closing_tag.start_row
  local tags = vim.tbl_filter(
    ---@param tag HtmlTagProps
    ---@return boolean
    function(tag)
      return not is_escaped(line, tag.start_col)
        and not is_in_code_span(node, buf, row, tag.start_col)
    end,
    html_tag_scanner.scan(line:sub(1, closing_tag.start_col), row, 0)
  )
  return find_unclosed(tags, closing_tag.name)
end

---@param tags HtmlTagProps[]
---@param candidate HtmlTagProps
---@return boolean
local function has_tag_at(tags, candidate)
  for _, tag in ipairs(tags) do
    if
      tag.start_row == candidate.start_row
      and tag.start_col == candidate.start_col
    then
      return true
    end
  end
  return false
end

---@param first HtmlTagProps
---@param second HtmlTagProps
---@return boolean
local function starts_before(first, second)
  if first.start_row ~= second.start_row then
    return first.start_row < second.start_row
  end
  return first.start_col < second.start_col
end

---@param node TSNode
---@param buf integer
---@param tags HtmlTagProps[]
local function recover_openings(node, buf, tags)
  ---@type HtmlTagProps[]
  local recovered_tags = {}
  for _, closing_tag in ipairs(tags) do
    if closing_tag.kind == HTML_TAG_KIND_ENUM.CLOSING then
      local row = closing_tag.start_row
      local line = buffer_line.read(buf, row)
      local opening_tag = find_paired_opening(node, buf, line, closing_tag)
      if opening_tag and not has_tag_at(tags, opening_tag) then
        recovered_tags[#recovered_tags + 1] = opening_tag
      end
    end
  end
  if #recovered_tags == 0 then return end
  vim.list_extend(tags, recovered_tags)
  table.sort(tags, starts_before)
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function html_tag_render.render(capture_dto, mod_context_dto)
  ---@type HtmlTagContextProps
  local context_dto = mod_context_dto
  local tags = collect_tags(capture_dto.node, context_dto.buf)
  if #tags == 0 then return end
  recover_openings(capture_dto.node, context_dto.buf, tags)
  html_element_renderer.render(tags, context_dto)
end

return html_tag_render
