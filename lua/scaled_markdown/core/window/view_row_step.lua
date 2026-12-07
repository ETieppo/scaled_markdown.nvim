---@class ViewTopProps
---@field topline integer
---@field topfill integer

---@class view_row_step
local view_row_step = {}

---@param line integer
---@return integer text_rows
---@return integer filler_rows
local function measure(line)
  local height = vim.api.nvim_win_text_height(
    0,
    { start_row = line - 1, end_row = line - 1 }
  )
  return height.all - height.fill, height.fill
end

---@param line integer
---@return integer
local function line_after(line)
  local fold_end = vim.fn.foldclosedend(line)
  return (fold_end == -1 and line or fold_end) + 1
end

---@param line integer
---@return integer
local function line_before(line)
  local fold_start = vim.fn.foldclosed(line - 1)
  return fold_start == -1 and line - 1 or fold_start
end

---@param line integer
---@return ViewTopProps?
local function first_visible_after(line)
  local last_line = vim.fn.line '$'
  line = line_after(line)
  while line <= last_line do
    local text_rows, filler_rows = measure(line)
    if text_rows + filler_rows > 0 then
      return { topline = line, topfill = filler_rows }
    end
    line = line_after(line)
  end
  return nil
end

---@param view ViewTopProps
---@return ViewTopProps?
function view_row_step.down(view)
  local line, filler = view.topline, view.topfill
  local text_rows = measure(line)
  if filler == 0 and text_rows == 0 then
    local visible = first_visible_after(line)
    if not visible then return nil end
    line, filler = visible.topline, visible.topfill
    text_rows = measure(line)
  end
  if filler > 1 or (filler == 1 and text_rows > 0) then
    return { topline = line, topfill = filler - 1 }
  end
  return first_visible_after(line)
end

---@param view ViewTopProps
---@return ViewTopProps?
function view_row_step.up(view)
  local line = view.topline
  local _, filler_rows = measure(line)
  if view.topfill < filler_rows then
    return { topline = line, topfill = view.topfill + 1 }
  end
  line = line_before(line)
  while line >= 1 do
    local text_rows
    text_rows, filler_rows = measure(line)
    if text_rows > 0 then return { topline = line, topfill = 0 } end
    if filler_rows > 0 then return { topline = line, topfill = 1 } end
    line = line_before(line)
  end
  return nil
end

return view_row_step
