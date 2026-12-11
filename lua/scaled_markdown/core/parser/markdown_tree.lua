local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'

---@class markdown_tree
local markdown_tree = {}

---@param buf integer
---@return vim.treesitter.LanguageTree?
function markdown_tree.parser(buf)
  local ok, parser = pcall(
    vim.treesitter.get_parser,
    buf,
    LANGUAGE_ENUM.MARKDOWN,
    { error = false }
  )
  return ok and parser or nil
end

---@param buf integer
---@return TSNode?
function markdown_tree.root(buf)
  local parser = markdown_tree.parser(buf)
  local tree = parser and parser:parse()[1]
  return tree and tree:root()
end

---@param text string
---@return TSNode
function markdown_tree.inline_root(text)
  local parser =
    vim.treesitter.get_string_parser(text, LANGUAGE_ENUM.MARKDOWN_INLINE)
  return parser:parse()[1]:root()
end

return markdown_tree
