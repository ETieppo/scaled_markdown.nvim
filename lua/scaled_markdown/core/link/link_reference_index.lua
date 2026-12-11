local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'

local LABEL_CAPTURE = 'label'
local DESTINATION_CAPTURE = 'destination'
local DEFINITION_QUERY = ([[
(link_reference_definition
  (link_label) @%s
  (link_destination) @%s)
]]):format(LABEL_CAPTURE, DESTINATION_CAPTURE)
local BRACKETS_PATTERN = '^%[(.*)%]$'
local WHITESPACE_RUN_PATTERN = '%s+'

---@class link_reference_index
local link_reference_index = {}

---@param label string
---@return string
function link_reference_index.normalize(label)
  local inner = label:match(BRACKETS_PATTERN) or label
  local collapsed = inner:gsub(WHITESPACE_RUN_PATTERN, ' ')
  return vim.fn.tolower(vim.trim(collapsed))
end

---@param buf integer
---@param label string
---@return string?
function link_reference_index.find(buf, label)
  local root = markdown_tree.root(buf)
  if not root then return nil end
  local wanted = link_reference_index.normalize(label)
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN, DEFINITION_QUERY)
  for _, match in query:iter_matches(root, buf) do
    ---@type string?
    local found_label = nil
    ---@type string?
    local destination = nil
    for id, nodes in pairs(match) do
      local text = vim.treesitter.get_node_text(nodes[1], buf)
      if query.captures[id] == LABEL_CAPTURE then found_label = text end
      if query.captures[id] == DESTINATION_CAPTURE then destination = text end
    end
    if
      found_label
      and link_reference_index.normalize(found_label) == wanted
    then
      return destination
    end
  end
  return nil
end

return link_reference_index
