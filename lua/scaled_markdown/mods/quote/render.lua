local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_ancestors = require 'scaled_markdown.core.parser.node_ancestors'
local node_range = require 'scaled_markdown.core.parser.node_range'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local BLOCK_QUOTE_NODE_TYPE = 'block_quote'
local QUOTE_MARKER = '>'
local QUOTE_MARKER_BYTE = QUOTE_MARKER:byte()
local QUOTE_PREFIX_PATTERN = '^[%s>]*'
local CALLOUT_MARKER_PATTERN = '()%[!(%a+)%]()'

---@alias QuoteContextProps RenderContextProps<QuoteConfigProps>

---@class quote_render
local quote_render = {}

---@param first_line string
---@param mod_config QuoteConfigProps
---@return CalloutMatchProps?
local function find_callout(first_line, mod_config)
  local prefix = first_line:match(QUOTE_PREFIX_PATTERN)
  local marker_start, callout_type, marker_end =
    first_line:match(CALLOUT_MARKER_PATTERN, #prefix + 1)
  if not callout_type or tonumber(marker_start) ~= #prefix + 1 then
    return nil
  end
  ---@type table<string, CalloutProps>
  local callouts_by_type = mod_config
  local callout_props = callouts_by_type[callout_type:upper()]
  if type(callout_props) ~= 'table' then return nil end
  return {
    props = callout_props,
    start_col = math.floor(tonumber(marker_start) --[[@as number]]) - 1,
    end_col = math.floor(tonumber(marker_end) --[[@as number]]) - 1,
  }
end

---@param first_line string
---@param mod_config QuoteConfigProps
---@return CalloutMatchProps
local function resolve_quote_props(first_line, mod_config)
  return find_callout(first_line, mod_config) or { props = mod_config }
end

---@param row integer
---@param line string
---@param bar_text string
---@param highlight_group string
---@param writer ExtmarkWriterProps
local function render_bars(row, line, bar_text, highlight_group, writer)
  local prefix = line:match(QUOTE_PREFIX_PATTERN)
  for byte_index = 1, #prefix do
    if prefix:byte(byte_index) == QUOTE_MARKER_BYTE then
      writer.set_extmark(row, byte_index - 1, {
        virt_text = { { bar_text, highlight_group } },
        virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
      })
    end
  end
end

---@param props CalloutProps
---@param position integer
---@param total integer
---@return string
local function resolve_bar_group(props, position, total)
  if props.color then return highlight_override.group(props.color, props) end
  return gradient_palette.group_for_position(position, total, nil, props)
end

---@param row integer
---@param callout CalloutMatchProps
---@param writer ExtmarkWriterProps
local function render_callout_title(row, callout, writer)
  concealed_range.hide(writer, row, callout.start_col, row, callout.end_col)
  inline_virtual_text.add(
    writer,
    row,
    callout.start_col,
    (callout.props.icon or '') .. (callout.props.title or ''),
    resolve_bar_group(callout.props, 0, 1)
  )
end

---@param buf integer
---@param row integer
---@param col integer
---@return TSNode?
local function find_outermost_quote(buf, row, col)
  local root = markdown_tree.root(buf)
  if not root then return nil end
  return node_ancestors.find_outermost_of_type(
    root:named_descendant_for_range(row, col, row, col),
    BLOCK_QUOTE_NODE_TYPE
  )
end

---@param row integer
---@param prefix_col integer
---@param mod_context_dto RenderContextProps<ModConfigProps>
---@return [string, string][]?
function quote_render.decorate_line_prefix(row, prefix_col, mod_context_dto)
  ---@type QuoteContextProps
  local context_dto = mod_context_dto
  local line = context_dto.line_at(row)
  local prefix = line:match(QUOTE_PREFIX_PATTERN):sub(1, prefix_col)
  local first_marker_col = prefix:find(QUOTE_MARKER, 1, true)
  if not first_marker_col then return nil end
  local quote_node =
    find_outermost_quote(context_dto.buf, row, first_marker_col - 1)
  if not quote_node then return nil end
  local first_row = quote_node:start()
  local _, _, end_row, end_col = quote_node:range()
  local last_row = node_range.last_row(end_row, end_col)
  local quote_props =
    resolve_quote_props(context_dto.line_at(first_row), context_dto.mod_config)
  if not config_toggle.is_enabled(quote_props.props) then return nil end
  local highlight_group = resolve_bar_group(
    quote_props.props,
    row - first_row,
    last_row - first_row + 1
  )
  ---@type [string, string][]
  local chunks = {}
  for byte_index = 1, #prefix do
    chunks[#chunks + 1] = prefix:byte(byte_index) == QUOTE_MARKER_BYTE
        and { quote_props.props.bar, highlight_group }
      or virtual_text_chunks.padding(1)
  end
  return chunks
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function quote_render.render(capture_dto, mod_context_dto)
  ---@type QuoteContextProps
  local context_dto = mod_context_dto
  if
    node_ancestors.count_of_type(capture_dto.node, BLOCK_QUOTE_NODE_TYPE) > 0
  then
    return
  end
  local first_row = capture_dto.start_row
  local last_row = node_range.last_row(capture_dto.end_row, capture_dto.end_col)
  local row_count = last_row - first_row + 1
  local quote_props =
    resolve_quote_props(context_dto.line_at(first_row), context_dto.mod_config)
  if not config_toggle.is_enabled(quote_props.props) then return end
  for row = first_row, last_row do
    local highlight_group =
      resolve_bar_group(quote_props.props, row - first_row, row_count)
    render_bars(
      row,
      context_dto.line_at(row),
      quote_props.props.bar,
      highlight_group,
      context_dto.writer
    )
  end
  if quote_props.start_col then
    render_callout_title(first_row, quote_props, context_dto.writer)
  end
end

return quote_render
