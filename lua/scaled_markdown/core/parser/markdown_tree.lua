local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'

---@class markdown_tree
local markdown_tree = {}

---@type string?
local last_inline_text = nil
---@type TSNode?
local last_inline_root = nil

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
  if last_inline_root and last_inline_text == text then
    return last_inline_root
  end
  local parser =
    vim.treesitter.get_string_parser(text, LANGUAGE_ENUM.MARKDOWN_INLINE)
  local root = parser:parse()[1]:root()
  last_inline_text, last_inline_root = text, root
  return root
end

return markdown_tree
