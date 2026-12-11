local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local HEADING_CAPTURE = 'heading'
local CONTENT_CAPTURE = 'content'
local HEADING_QUERY = ([[
(atx_heading (inline) @%s) @%s
(setext_heading (paragraph (inline) @%s)) @%s
]]):format(CONTENT_CAPTURE, HEADING_CAPTURE, CONTENT_CAPTURE, HEADING_CAPTURE)
local CLOSING_SEQUENCE_PATTERN = '%s+#+$'
local LINE_BREAK_PATTERN = '%s*\n%s*'
local WORD_CLASS = 2
local FIRST_SCRIPT_CLASS = 0x100
local SPACE = ' '
local HYPHEN = '-'
local DUPLICATE_FORMAT = '%s-%d'
local HTML_ANCHOR_FORMAT = '%%f[%%w](%s)%%s*=%%s*["\']%s["\']'
---@type string[]
local HTML_ANCHOR_ATTRIBUTES = { 'id', 'name' }

---@class heading_anchor
local heading_anchor = {}

---@param character string
---@return boolean
local function is_word_character(character)
  local class = vim.fn.charclass(character)
  return class == WORD_CLASS or class >= FIRST_SCRIPT_CLASS
end

---@param text string
---@return string
function heading_anchor.slug(text)
  ---@type string[]
  local kept = {}
  local lowered = vim.fn.tolower(inline_markup.strip(text))
  for _, character in ipairs(utf8_text.split_characters(lowered)) do
    if character == SPACE or character == HYPHEN then
      kept[#kept + 1] = HYPHEN
    elseif is_word_character(character) then
      kept[#kept + 1] = character
    end
  end
  return table.concat(kept)
end

---@param buf integer
---@return table<string, integer>
local function rows_by_slug(buf)
  ---@type table<string, integer>
  local rows = {}
  local root = markdown_tree.root(buf)
  if not root then return rows end
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN, HEADING_QUERY)
  ---@type table<string, integer>
  local count_by_slug = {}
  for _, match in query:iter_matches(root, buf) do
    ---@type integer?
    local row = nil
    ---@type string?
    local text = nil
    for id, nodes in pairs(match) do
      if query.captures[id] == HEADING_CAPTURE then
        row = nodes[1]:start()
      else
        text = vim.treesitter.get_node_text(nodes[1], buf)
      end
    end
    if row and text then
      local content = vim.trim(
        (
          text
            :gsub(LINE_BREAK_PATTERN, SPACE)
            :gsub(CLOSING_SEQUENCE_PATTERN, '')
        )
      )
      local slug = heading_anchor.slug(content)
      local count = count_by_slug[slug]
      count_by_slug[slug] = (count or -1) + 1
      local unique_slug = count and DUPLICATE_FORMAT:format(slug, count + 1)
        or slug
      rows[unique_slug] = rows[unique_slug] or row
    end
  end
  return rows
end

---@param buf integer
---@param anchor string
---@return integer?
local function find_html_anchor(buf, anchor)
  local escaped = vim.pesc(anchor)
  for index, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    for _, attribute in ipairs(HTML_ANCHOR_ATTRIBUTES) do
      if line:find(HTML_ANCHOR_FORMAT:format(attribute, escaped)) then
        return index - 1
      end
    end
  end
  return nil
end

---@param buf integer
---@param anchor string
---@return integer?
function heading_anchor.find_row(buf, anchor)
  local wanted = vim.fn.tolower(vim.uri_decode(anchor))
  return rows_by_slug(buf)[wanted] or find_html_anchor(buf, anchor)
end

return heading_anchor
