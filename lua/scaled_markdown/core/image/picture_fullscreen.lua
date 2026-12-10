local animation_player = require 'scaled_markdown.core.image.animation_player'
local buffer_renderer_registry =
  require 'scaled_markdown.core.render.buffer_renderer_registry'
local buffer_state_store =
  require 'scaled_markdown.core.buffer.buffer_state_store'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local node_width = require 'scaled_markdown.core.render.node_width'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'

local NORMAL_MODE = 'n'
---@type string[]
local PLAY_KEYS = { '<Space>', '<CR>' }
---@type string[]
local CLOSE_KEYS = { 'f', 'q', '<Esc>' }
---@type string[]
local CLOSE_EVENTS = { 'BufLeave', 'BufWipeout' }
local FLOAT_HIGHLIGHT = 'NormalFloat:Normal'
local FLOAT_ZINDEX = 60
local MIN_BOTTOM_ROWS = 1

---@class FullscreenProps
---@field buf integer
---@field win integer
---@field picture PlacedPictureProps
---@field image_id? integer

---@class picture_fullscreen
local picture_fullscreen = {}

---@type FullscreenProps?
local current = nil

---@return vim.api.keyset.win_config
local function float_config()
  return {
    relative = 'editor',
    row = 0,
    col = 0,
    width = vim.o.columns,
    height = vim.o.lines - math.max(vim.o.cmdheight, MIN_BOTTOM_ROWS),
    style = 'minimal',
    border = 'none',
    zindex = FLOAT_ZINDEX,
  }
end

---@param fullscreen FullscreenProps
---@param height integer
local function fill_lines(fullscreen, height)
  ---@type string[]
  local lines = {}
  for index = 1, height do
    lines[index] = ''
  end
  vim.bo[fullscreen.buf].modifiable = true
  vim.api.nvim_buf_set_lines(fullscreen.buf, 0, -1, false, lines)
  vim.bo[fullscreen.buf].modifiable = false
  vim.api.nvim_win_set_cursor(fullscreen.win, { height, 0 })
end

---@param fullscreen FullscreenProps
local function render(fullscreen)
  if not vim.api.nvim_win_is_valid(fullscreen.win) then return end
  local columns = vim.api.nvim_win_get_width(fullscreen.win)
  local rows = vim.api.nvim_win_get_height(fullscreen.win)
  local source, motion = fullscreen.picture.source, fullscreen.picture.motion
  image_placement_registry.clear(fullscreen.buf)
  image_demand.clear(fullscreen.buf)
  local art = image_service.request {
    buf = fullscreen.buf,
    source = source,
    max_columns = columns,
    max_rows = rows,
    width_columns = columns,
    motion = motion and {
      loop = motion.loop,
      autoplay = true,
      is_fullscreen = true,
    } or nil,
  } or image_service.last_drawn(source.path)
  fullscreen.image_id = art and art.positioned_image_id or nil
  if art then
    image_placement_registry.add(fullscreen.buf, {
      row = node_width.center(rows, art.rows),
      col = 0,
      col_offset = node_width.center(columns, art.columns),
      image_id = art.positioned_image_id,
    })
  end
  positioned_image_painter.schedule()
end

function picture_fullscreen.close()
  local fullscreen = current
  current = nil
  if not fullscreen then return end
  buffer_state_store.mark_detached(fullscreen.buf)
  buffer_renderer_registry.clear(fullscreen.buf)
  image_placement_registry.clear(fullscreen.buf)
  image_demand.clear(fullscreen.buf)
  if vim.api.nvim_win_is_valid(fullscreen.win) then
    vim.api.nvim_win_close(fullscreen.win, true)
  end
  positioned_image_painter.request_repaint()
end

---@param fullscreen FullscreenProps
local function register_keys(fullscreen)
  local options = { buffer = fullscreen.buf, nowait = true }
  for _, key in ipairs(PLAY_KEYS) do
    vim.keymap.set(NORMAL_MODE, key, function()
      if fullscreen.image_id then
        animation_player.toggle(fullscreen.image_id)
      end
    end, options)
  end
  for _, key in ipairs(CLOSE_KEYS) do
    vim.keymap.set(NORMAL_MODE, key, picture_fullscreen.close, options)
  end
end

---@param fullscreen FullscreenProps
local function register_autocmds(fullscreen)
  vim.api.nvim_create_autocmd(CLOSE_EVENTS, {
    buffer = fullscreen.buf,
    callback = vim.schedule_wrap(function()
      if current == fullscreen then picture_fullscreen.close() end
    end),
  })
  vim.api.nvim_create_autocmd('VimResized', {
    buffer = fullscreen.buf,
    callback = function()
      if current ~= fullscreen then return end
      local config = float_config()
      vim.api.nvim_win_set_config(fullscreen.win, config)
      fill_lines(fullscreen, config.height)
      render(fullscreen)
    end,
  })
end

---@param picture PlacedPictureProps
function picture_fullscreen.open(picture)
  picture_fullscreen.close()
  local config = float_config()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  local win = vim.api.nvim_open_win(buf, true, config)
  vim.wo[win].winhighlight = FLOAT_HIGHLIGHT
  ---@type FullscreenProps
  local fullscreen = { buf = buf, win = win, picture = picture }
  current = fullscreen
  fill_lines(fullscreen, config.height)
  register_keys(fullscreen)
  register_autocmds(fullscreen)
  buffer_state_store.mark_attached(buf)
  buffer_renderer_registry.set(buf, function() render(fullscreen) end)
  render(fullscreen)
end

return picture_fullscreen
