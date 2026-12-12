local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local query_matches = require 'scaled_markdown.core.parser.query_matches'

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
  for _, node_by_capture in ipairs(query_matches.collect(query, root, buf)) do
    local label_node = node_by_capture[LABEL_CAPTURE]
    local destination_node = node_by_capture[DESTINATION_CAPTURE]
    if
      label_node
      and destination_node
      and link_reference_index.normalize(
          vim.treesitter.get_node_text(label_node, buf)
        )
        == wanted
    then
      return vim.treesitter.get_node_text(destination_node, buf)
    end
  end
  return nil
end

return link_reference_index
