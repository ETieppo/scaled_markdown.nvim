local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local buffer_state_store =
  require 'scaled_markdown.core.buffer.buffer_state_store'
local extmark_batch = require 'scaled_markdown.core.render.extmark_batch'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'

local STATE_SEPARATOR = ','

---@class image_redraw_watcher
local image_redraw_watcher = {}

---@type table<integer, boolean>
local is_image_row = {}
local drawn_state = ''
local has_changed = false

---@param buf integer
---@return boolean
local function collect_image_rows(buf)
  is_image_row = {}
  if not buffer_state_store.is_attached(buf) then return false end
  for _, placement in ipairs(image_placement_registry.list(buf)) do
    is_image_row[placement.row] = true
    is_image_row[placement.row + 1] = true
  end
  return next(is_image_row) ~= nil
end

---@return string
local function read_state()
  local view = vim.fn.winsaveview()
  return table.concat({
    vim.api.nvim_get_current_win(),
    vim.api.nvim_get_current_buf(),
    vim.b.changedtick,
    view.lnum,
    view.col,
    view.topline,
    view.topfill,
    extmark_batch.change_count(),
  }, STATE_SEPARATOR)
end

local function note_state()
  local state = read_state()
  has_changed = state ~= drawn_state
  drawn_state = state
end

local function on_image_row_redrawn()
  if has_changed then
    positioned_image_painter.request_damage_check()
  else
    positioned_image_painter.request_repaint()
  end
end

function image_redraw_watcher.start()
  vim.api.nvim_set_decoration_provider(
    vim.api.nvim_create_namespace(CORE_CONSTANTS.IMAGE_REDRAW_NAMESPACE_NAME),
    {
      on_start = note_state,
      on_win = function(_, _, buf) return collect_image_rows(buf) end,
      on_line = function(_, _, _, row)
        if is_image_row[row] then on_image_row_redrawn() end
      end,
    }
  )
end

return image_redraw_watcher
