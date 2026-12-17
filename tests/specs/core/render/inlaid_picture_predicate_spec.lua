local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local OTHER_IMAGES_QUERY =
  '((image) @image (#not-scaled-markdown-inlaid? @image))'

---@param source integer|string
---@param text string
---@return integer[]
local function find_columns(source, text)
  local parser = vim.treesitter.get_string_parser(text, 'markdown_inline')
  local root = assert(parser:parse())[1]:root()
  local query =
    vim.treesitter.query.parse('markdown_inline', OTHER_IMAGES_QUERY)
  ---@type integer[]
  local columns = {}
  for _, node in query:iter_captures(root, source) do
    local _, column = node:range()
    columns[#columns + 1] = column
  end
  return columns
end

spec.describe('inlaid picture predicate', function()
  spec.it('tells other plugins which images are already drawn', function()
    local line = 'a ![x](x.png) ![y](y.png)'
    plugin_session.start()
    local buf = buffer_factory.from_lines { line }
    inlaid_picture_registry.clear(buf)
    expect.deep_equal(find_columns(buf, line), { 2, 14 }, 'none drawn')
    inlaid_picture_registry.add(buf, 0, 2)
    expect.deep_equal(find_columns(buf, line), { 14 }, 'first one drawn')
    expect.deep_equal(find_columns(line, line), { 2, 14 }, 'other text')
    inlaid_picture_registry.clear(buf)
    expect.deep_equal(find_columns(buf, line), { 2, 14 }, 'cleared')
  end)
end)
