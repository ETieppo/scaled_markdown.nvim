local buffer_keymap = require 'scaled_markdown.core.buffer.buffer_keymap'
local config_store = require 'scaled_markdown.core.config.config_store'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local view_row_step = require 'scaled_markdown.core.window.view_row_step'
local window_option_guard =
  require 'scaled_markdown.core.window.window_option_guard'

local DESCRIPTION = 'Scroll past a picture row by row'
local SCROLLOFF_OPTION = 'scrolloff'
local NEARBY_LINES = 10
local MAX_ROWS_PER_MOVE = 3
local NO_SCROLLOFF = 0
local MAX_ROWS_PER_RENDER = 8
---@type table<string, 'j'|'k'>
local MOTION_BY_KEY = { j = 'j', k = 'k', ['<Down>'] = 'j', ['<Up>'] = 'k' }
---@type table<'j'|'k', fun(view: ViewTopProps): ViewTopProps?>
local STEP_BY_MOTION = { j = view_row_step.down, k = view_row_step.up }
---@type table<'j'|'k', string>
local STEP_MAPPING_BY_MOTION = {
  j = '<Plug>(ScaledMarkdownPictureStepDown)',
  k = '<Plug>(ScaledMarkdownPictureStepUp)',
}
---@type vim.keymap.set.Opts
local STEP_KEY_OPTIONS = { expr = true, remap = true }

---@class LoweredScrolloffProps
---@field local_value integer
---@field line integer

---@class picture_scroll
local picture_scroll = {}

---@type table<integer, BufferKeymapProps>
local keymaps_by_buffer = {}
---@type table<integer, LoweredScrolloffProps>
local lowered_by_window = {}

---@param win integer
---@param value integer
local function set_scrolloff(win, value)
  window_option_guard.set_local(win, SCROLLOFF_OPTION, value)
end

---@param win integer
---@return integer
local function own_scrolloff(win)
  return vim.api.nvim_get_option_value(
    SCROLLOFF_OPTION,
    { scope = 'local', win = win }
  )
end

---@param win integer
function picture_scroll.restore_scrolloff(win)
  local lowered = lowered_by_window[win]
  lowered_by_window[win] = nil
  if lowered and vim.api.nvim_win_is_valid(win) then
    set_scrolloff(win, lowered.local_value)
  end
end

---@return vim.fn.winsaveview.ret
local function settled_view()
  vim.fn.line 'w$'
  vim.fn.line 'w0'
  return vim.fn.winsaveview()
end

---@param win integer
---@param view vim.fn.winsaveview.ret
---@param local_value integer
local function hold_without_scrolloff(win, view, local_value)
  set_scrolloff(win, NO_SCROLLOFF)
  vim.fn.winrestview(view)
  lowered_by_window[win] = { local_value = local_value, line = view.lnum }
end

---@param buf integer
function picture_scroll.on_cursor_moved(buf)
  local win = vim.api.nvim_get_current_win()
  local lowered = lowered_by_window[win]
  if not lowered or vim.api.nvim_win_get_buf(win) ~= buf then return end
  local view = vim.fn.winsaveview()
  if view.lnum == lowered.line then return end
  picture_scroll.restore_scrolloff(win)
  if settled_view().lnum ~= view.lnum then
    hold_without_scrolloff(win, view, lowered.local_value)
  end
end

---@param win integer
---@param line integer
function picture_scroll.move_cursor(win, line)
  local lowered = lowered_by_window[win]
  local local_value = lowered and lowered.local_value or own_scrolloff(win)
  local view = vim.fn.winsaveview()
  view.lnum = line
  vim.fn.winrestview { lnum = line }
  if settled_view().lnum == line then return end
  hold_without_scrolloff(win, view, local_value)
end

---@param buf integer
---@param first_line number
---@param last_line number
---@return boolean
local function has_picture_between(buf, first_line, last_line)
  for _, placement in ipairs(image_placement_registry.list(buf)) do
    local line = placement.row + 1
    if placement.picture and line >= first_line and line <= last_line then
      return true
    end
  end
  return false
end

---@param buf integer
---@return boolean
local function has_picture_nearby(buf)
  return has_picture_between(
    buf,
    vim.fn.line 'w0' - NEARBY_LINES,
    vim.fn.line 'w$' + NEARBY_LINES
  )
end

---@param view vim.fn.winsaveview.ret
---@param top ViewTopProps
---@return boolean
local function try_view(view, top)
  vim.fn.winrestview(vim.tbl_extend('force', view, top))
  local applied = settled_view()
  return applied.topline == top.topline
    and applied.topfill == top.topfill
    and applied.lnum == view.lnum
end

---@param view vim.fn.winsaveview.ret
---@param step fun(view: ViewTopProps): ViewTopProps?
---@param max_rows integer
---@return ViewTopProps[]
local function collect_tops(view, step, max_rows)
  ---@type ViewTopProps[]
  local tops = { { topline = view.topline, topfill = view.topfill } }
  for _ = 1, max_rows do
    local next_top = step(tops[#tops])
    if not next_top then break end
    tops[#tops + 1] = next_top
  end
  return tops
end

---@param from vim.fn.winsaveview.ret
---@param to vim.fn.winsaveview.ret
---@param tops ViewTopProps[]
---@return boolean
local function try_tops(from, to, tops)
  for _, top in ipairs(tops) do
    if try_view(to, top) then return true end
  end
  return tops[2] ~= nil and try_view(from, tops[2])
end

---@param win integer
---@return integer
local function highest_distinct_scrolloff(win)
  return math.ceil(vim.api.nvim_win_get_height(win) / 2) + 1
end

---@param win integer
---@param motion 'j'|'k'
---@return vim.fn.winsaveview.ret
local function move_without_scrolloff(win, motion)
  set_scrolloff(win, NO_SCROLLOFF)
  vim.cmd.normal { motion, bang = true }
  return vim.fn.winsaveview()
end

---@param motion 'j'|'k'
function picture_scroll.step(motion)
  local win = vim.api.nvim_get_current_win()
  local from = vim.fn.winsaveview()
  picture_scroll.restore_scrolloff(win)
  local local_value = own_scrolloff(win)
  local wanted = vim.wo[win].scrolloff
  local tops = collect_tops(from, STEP_BY_MOTION[motion], MAX_ROWS_PER_MOVE)
  local to = move_without_scrolloff(win, motion)
  local highest = math.min(wanted, highest_distinct_scrolloff(win))
  for lowered = highest, 0, -1 do
    local is_wanted = lowered == highest
    set_scrolloff(win, is_wanted and local_value or lowered)
    if try_tops(from, to, tops) then
      if not is_wanted and lowered < wanted then
        lowered_by_window[win] =
          { local_value = local_value, line = vim.fn.line '.' }
      else
        set_scrolloff(win, local_value)
      end
      return
    end
  end
  vim.fn.winrestview(to)
  lowered_by_window[win] = { local_value = local_value, line = vim.fn.line '.' }
end

---@param buf integer
---@return vim.fn.winsaveview.ret?
function picture_scroll.save_view(buf)
  if vim.api.nvim_get_current_buf() ~= buf then return nil end
  if not keymaps_by_buffer[buf] then return nil end
  return vim.fn.winsaveview()
end

---@param buf integer
---@param view vim.fn.winsaveview.ret?
function picture_scroll.keep_view(buf, view)
  if not view or not has_picture_nearby(buf) then return end
  local current = vim.fn.winsaveview()
  if current.topline == view.topline and current.topfill == view.topfill then
    return
  end
  for _, step in ipairs { view_row_step.down, view_row_step.up } do
    for _, top in ipairs(collect_tops(view, step, MAX_ROWS_PER_RENDER)) do
      if try_view(view, top) then return end
    end
  end
  vim.fn.winrestview(current)
end

---@param buf integer
---@param key string
---@return string
local function resolve_key(buf, key)
  local is_plain = vim.v.count == 0
    and vim.fn.reg_recording() == ''
    and vim.fn.reg_executing() == ''
  if not is_plain or not has_picture_nearby(buf) then return key end
  return STEP_MAPPING_BY_MOTION[MOTION_BY_KEY[key]]
end

---@param buf integer
local function map(buf)
  local keymap = buffer_keymap.new(buf)
  for motion, step_mapping in pairs(STEP_MAPPING_BY_MOTION) do
    buffer_keymap.map(
      keymap,
      step_mapping,
      DESCRIPTION,
      function() picture_scroll.step(motion) end
    )
  end
  for key in pairs(MOTION_BY_KEY) do
    buffer_keymap.map_unmapped(
      keymap,
      key,
      DESCRIPTION,
      function() return resolve_key(buf, key) end,
      STEP_KEY_OPTIONS
    )
  end
  keymaps_by_buffer[buf] = keymap
end

---@param buf integer
function picture_scroll.release(buf)
  local keymap = keymaps_by_buffer[buf]
  keymaps_by_buffer[buf] = nil
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    picture_scroll.restore_scrolloff(win)
  end
  if keymap then buffer_keymap.release(keymap) end
end

---@param buf integer
---@return boolean
local function has_pictures(buf) return has_picture_between(buf, 1, math.huge) end

---@param buf integer
function picture_scroll.update(buf)
  local images = config_store.get().images --[[@as ImagesProps]]
  if not images.smooth_scroll or not has_pictures(buf) then
    if keymaps_by_buffer[buf] then picture_scroll.release(buf) end
  elseif not keymaps_by_buffer[buf] then
    map(buf)
  end
end

return picture_scroll
