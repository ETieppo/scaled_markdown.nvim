local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'

local PREDICATE_NAME = 'scaled-markdown-inlaid?'
local CAPTURE_POSITION = 2

---@class inlaid_picture_predicate
local inlaid_picture_predicate = {}

---@param match table<integer, TSNode[]>
---@param _ integer
---@param source integer|string
---@param predicate any[]
---@return boolean
local function is_inlaid(match, _, source, predicate)
  local nodes = match[predicate[CAPTURE_POSITION]]
  if type(source) ~= 'number' or not nodes or not nodes[1] then return false end
  local row, col = nodes[1]:range()
  return inlaid_picture_registry.includes(source, row, col)
end

function inlaid_picture_predicate.register()
  vim.treesitter.query.add_predicate(
    PREDICATE_NAME,
    is_inlaid,
    { force = true }
  )
end

return inlaid_picture_predicate
