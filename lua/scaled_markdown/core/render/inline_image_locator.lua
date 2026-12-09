local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local WRAP_SKIPS_HIDDEN_TEXT = vim.fn.has 'nvim-0.13' == 1

---@class inline_image_locator
local inline_image_locator = {}

---@param win integer
---@param line_number integer
---@param col integer
---@param last_screen_col integer
---@return integer
local function screen_row_of(win, line_number, col, last_screen_col)
  local position = vim.fn.screenpos(win, line_number, col + 1)
  if position.endcol <= last_screen_col then return position.row end
  return vim.fn.screenpos(win, line_number, col + 2).row
end

---@param win integer
---@param placement ImagePlacementProps
---@param last_cell integer
---@param count_hidden? ConcealedColumnCounterFn
---@return integer
local function column_after_reserved_cells(
  win,
  placement,
  last_cell,
  count_hidden
)
  local buf = vim.api.nvim_win_get_buf(win)
  local line = vim.api.nvim_buf_get_lines(
    buf,
    placement.row,
    placement.row + 1,
    false
  )[1] or ''
  local character = vim.fn.strcharpart(line:sub(placement.col + 1), 0, 1)
  local shown_cells = math.max(1, utf8_text.display_width(character))
  if count_hidden then
    shown_cells = shown_cells
      - count_hidden(placement.row, placement.col + #character)
      + count_hidden(placement.row, placement.col)
  end
  return last_cell - shown_cells + 1
end

---@param win integer
---@param placement ImagePlacementProps
---@param window_rect ScreenRectProps
---@param columns integer
---@param count_hidden ConcealedColumnCounterFn
---@return integer? top
---@return integer? left
function inline_image_locator.locate(
  win,
  placement,
  window_rect,
  columns,
  count_hidden
)
  local line_number = placement.row + 1
  local position = vim.fn.screenpos(win, line_number, placement.col + 1)
  if position.row == 0 then return nil end
  local is_wrapped = vim.wo[win].wrap
  local is_hidden_text_skipped = is_wrapped and WRAP_SKIPS_HIDDEN_TEXT
  local column_after = column_after_reserved_cells(
    win,
    placement,
    position.endcol,
    is_hidden_text_skipped and count_hidden or nil
  )
  local left = column_after - columns
  if
    is_wrapped
    and (column_after - 1 > window_rect.right or left < window_rect.left)
  then
    inline_picture_wrap.report_split(win, placement.row, placement.col)
    return nil
  end
  if is_hidden_text_skipped then return position.row, left end
  local starts_on_row = not is_wrapped
    or vim.fn.screenpos(win, line_number, 1).row == position.row
  local hidden_columns = count_hidden(
    placement.row,
    placement.col,
    not starts_on_row
        and function(col)
          return screen_row_of(win, line_number, col, window_rect.right)
            == position.row
        end
      or nil
  )
  return position.row, left - hidden_columns
end

return inline_image_locator
