local buffer_line = require 'scaled_markdown.core.buffer.buffer_line'
local buffer_state_store =
  require 'scaled_markdown.core.buffer.buffer_state_store'
local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local inline_image_locator =
  require 'scaled_markdown.core.render.inline_image_locator'
local node_width = require 'scaled_markdown.core.render.node_width'

local BORDER_WIDTH = 1
local TOP_BORDER_INDEX = 2
local RIGHT_BORDER_INDEX = 4
local BOTTOM_BORDER_INDEX = 6
local LEFT_BORDER_INDEX = 8
local LAST_ROW_MARGIN = 1
local NO_PAYLOAD = ''

---@class WindowBorderProps
---@field top integer
---@field right integer
---@field bottom integer
---@field left integer

---@class screen_image_geometry
local screen_image_geometry = {}

---@param first ScreenRectProps
---@param second ScreenRectProps
---@return boolean
local function overlaps(first, second)
  return first.top <= second.bottom
    and second.top <= first.bottom
    and first.left <= second.right
    and second.left <= first.right
end

---@param outer ScreenRectProps
---@param inner ScreenRectProps
---@return boolean
local function contains(outer, inner)
  return inner.top >= outer.top
    and inner.bottom <= outer.bottom
    and inner.left >= outer.left
    and inner.right <= outer.right
end

---@param win integer
---@return boolean
local function is_floating(win)
  return vim.api.nvim_win_get_config(win).relative ~= ''
end

---@param win integer
---@return WindowBorderProps
local function border_widths(win)
  local border = vim.api.nvim_win_get_config(win).border
  ---@param index integer
  ---@return integer
  local function width(index)
    if type(border) ~= 'table' or #border == 0 then return 0 end
    local side = border[(index - 1) % #border + 1]
    local character = type(side) == 'table' and side[1] or side
    return character ~= '' and BORDER_WIDTH or 0
  end
  return {
    top = width(TOP_BORDER_INDEX),
    right = width(RIGHT_BORDER_INDEX),
    bottom = width(BOTTOM_BORDER_INDEX),
    left = width(LEFT_BORDER_INDEX),
  }
end

---@param win integer
---@return ScreenRectProps?
local function text_area_rect(win)
  local window_info = vim.fn.getwininfo(win)[1]
  if not window_info then return nil end
  local border = border_widths(win)
  local top = window_info.winrow + border.top + (window_info.winbar or 0)
  local left = window_info.wincol + border.left
  return {
    top = top,
    left = left + window_info.textoff,
    bottom = top + window_info.height - 1,
    right = left + window_info.width - 1,
  }
end

---@param win integer
---@return ScreenRectProps?
local function floating_rect(win)
  local window_info = vim.fn.getwininfo(win)[1]
  if not window_info then return nil end
  local border = border_widths(win)
  local inner_height = window_info.height + (window_info.winbar or 0)
  return {
    top = window_info.winrow,
    left = window_info.wincol,
    bottom = window_info.winrow + border.top + inner_height + border.bottom - 1,
    right = window_info.wincol
      + border.left
      + window_info.width
      + border.right
      - 1,
  }
end

---@param float integer
---@param win integer
---@return boolean
local function is_above(float, win)
  if float == win then return false end
  local float_config = vim.api.nvim_win_get_config(float)
  if float_config.hide then return false end
  if not is_floating(win) then return true end
  local win_zindex = vim.api.nvim_win_get_config(win).zindex
  if float_config.zindex ~= win_zindex then
    return float_config.zindex > win_zindex
  end
  return float > win
end

---@param win integer
---@return ScreenRectProps[]
local function collect_covering_rects(win)
  ---@type ScreenRectProps[]
  local rects = {}
  for _, other_win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_floating(other_win) and is_above(other_win, win) then
      rects[#rects + 1] = floating_rect(other_win)
    end
  end
  local popup = vim.fn.pum_getpos()
  if popup and popup.height then
    rects[#rects + 1] = {
      top = popup.row + 1,
      left = popup.col + 1,
      bottom = popup.row + popup.height,
      right = popup.col + popup.width + (popup.scrollbar and 1 or 0),
    }
  end
  return rects
end

---@return integer
local function last_drawable_row()
  return math.min(vim.o.lines - vim.o.cmdheight, vim.o.lines - LAST_ROW_MARGIN)
end

---@param image_rect ScreenRectProps
---@param window_rect ScreenRectProps
---@param covering_rects ScreenRectProps[]
---@return boolean
local function is_drawable(image_rect, window_rect, covering_rects)
  if not contains(window_rect, image_rect) then return false end
  if image_rect.bottom > last_drawable_row() then return false end
  for _, covering_rect in ipairs(covering_rects) do
    if overlaps(image_rect, covering_rect) then return false end
  end
  return true
end

---@param image_rect ScreenRectProps
---@param covering_rects ScreenRectProps[]
---@return boolean
local function is_hidden(image_rect, covering_rects)
  for _, covering_rect in ipairs(covering_rects) do
    if contains(covering_rect, image_rect) then return true end
  end
  return false
end

---@param win integer
---@param placement ImagePlacementProps
---@param window_rect ScreenRectProps
---@return integer
local function offset_col(win, placement, window_rect)
  local left = window_rect.left
  if not placement.is_window_anchored then
    left = left - vim.fn.getwininfo(win)[1].leftcol
  end
  if placement.col_offset then return left + placement.col_offset end
  local line = buffer_line.read(vim.api.nvim_win_get_buf(win), placement.row)
  return left + node_width.measure_prefix_width(line, placement.col)
end

---@param win integer
---@param placement ImagePlacementProps
---@param window_rect ScreenRectProps
---@return integer?
local function filler_top_row(win, placement, window_rect)
  local view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
  if view.topfill == 0 or view.topline ~= placement.row + 2 then return nil end
  local filler_rows = vim.api.nvim_win_text_height(win, {
    start_row = view.topline - 1,
    end_row = view.topline - 1,
  }).fill
  return window_rect.top + view.topfill - filler_rows - 1
end

---@param win integer
---@param placement ImagePlacementProps
---@param view vim.fn.winsaveview.ret
---@return boolean
local function is_measurable(win, placement, view)
  local row = placement.row
  if row < view.topline - 1 then return false end
  local is_below_window = row >= vim.fn.line('w$', win)
  if is_below_window then return (placement.row_offset or 0) < 0 end
  return view.leftcol > 0
end

---@param win integer
---@param placement ImagePlacementProps
---@param window_rect ScreenRectProps
---@return integer?
local function measured_top_row(win, placement, window_rect)
  local view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
  if not is_measurable(win, placement, view) then return nil end
  local top_row = view.topline - 1
  local row = placement.row
  local heights =
    vim.api.nvim_win_text_height(win, { start_row = top_row, end_row = row })
  local own_text = vim.api.nvim_win_text_height(
    win,
    { start_row = row, start_vcol = 0, end_row = row }
  )
  local top_filler = vim.api.nvim_win_text_height(
    win,
    { start_row = top_row, end_row = top_row }
  ).fill
  local hidden_filler = top_filler - view.topfill
  return window_rect.top + heights.all - own_text.all - hidden_filler
end

---@param win integer
---@param placement ImagePlacementProps
---@param window_rect ScreenRectProps
---@param columns integer
---@param count_hidden ConcealedColumnCounterFn
---@return integer? top
---@return integer? left
local function locate(win, placement, window_rect, columns, count_hidden)
  local fold_start = vim.api.nvim_win_call(
    win,
    function() return vim.fn.foldclosed(placement.row + 1) end
  )
  if fold_start ~= -1 then return nil end
  if placement.is_inline then
    return inline_image_locator.locate(
      win,
      placement,
      window_rect,
      columns,
      count_hidden
    )
  end
  local position = vim.fn.screenpos(win, placement.row + 1, placement.col + 1)
  if position.row > 0 then
    local left = placement.col_offset
        and offset_col(win, placement, window_rect)
      or position.col
    return position.row, left
  end
  local top = filler_top_row(win, placement, window_rect)
    or measured_top_row(win, placement, window_rect)
  if not top then return nil end
  return top, offset_col(win, placement, window_rect)
end

---@param win integer
---@param placements ImagePlacementProps[]
---@param covering_rects ScreenRectProps[]
---@param screen_placements ScreenImagePlacementProps[]
local function collect_window(
  win,
  placements,
  covering_rects,
  screen_placements
)
  local window_rect = text_area_rect(win)
  if not window_rect then return end
  local count_hidden = concealed_columns.counter(win)
  for _, placement in ipairs(placements) do
    local image = graphics_image_registry.positioned(placement.image_id)
    local top, left
    if image and image.payload ~= NO_PAYLOAD then
      top, left =
        locate(win, placement, window_rect, image.columns, count_hidden)
    end
    if top then top = top + (placement.row_offset or 0) end
    if image and top and left then
      left = math.max(left, window_rect.left)
      local right = left + image.columns - 1
      ---@type ScreenRectProps
      local image_rect =
        { top = top, left = left, bottom = top + image.rows - 1, right = right }
      local is_placeholder_seen = image.shown_payload ~= nil
        and overlaps(image_rect, window_rect)
      if
        is_placeholder_seen
        or is_drawable(image_rect, window_rect, covering_rects)
      then
        screen_placements[#screen_placements + 1] = {
          screen_row = top,
          screen_col = left,
          image_id = placement.image_id,
          is_hidden = is_hidden(image_rect, covering_rects) or nil,
        }
      else
        for strip_index = 1, #(image.strips or {}) do
          local row = top + strip_index - 1
          ---@type ScreenRectProps
          local strip_rect =
            { top = row, left = left, bottom = row, right = right }
          if is_drawable(strip_rect, window_rect, covering_rects) then
            screen_placements[#screen_placements + 1] = {
              screen_row = row,
              screen_col = left,
              image_id = placement.image_id,
              strip = strip_index,
            }
          end
        end
      end
    end
  end
end

---@return ScreenImagePlacementProps[]
function screen_image_geometry.collect()
  ---@type ScreenImagePlacementProps[]
  local screen_placements = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if buffer_state_store.is_attached(buf) then
      collect_window(
        win,
        image_placement_registry.list(buf),
        collect_covering_rects(win),
        screen_placements
      )
    end
  end
  return screen_placements
end

return screen_image_geometry
