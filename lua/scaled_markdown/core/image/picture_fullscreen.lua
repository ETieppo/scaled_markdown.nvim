local animation_player = require 'scaled_markdown.core.image.animation_player'
local buffer_renderer_registry =
  require 'scaled_markdown.core.render.buffer_renderer_registry'
local buffer_keymap = require 'scaled_markdown.core.buffer.buffer_keymap'
local buffer_state_store =
  require 'scaled_markdown.core.buffer.buffer_state_store'
local config_store = require 'scaled_markdown.core.config.config_store'
local fullscreen_cells = require 'scaled_markdown.core.image.fullscreen_cells'
local fullscreen_drawing =
  require 'scaled_markdown.core.image.fullscreen_drawing'
local fullscreen_view = require 'scaled_markdown.core.image.fullscreen_view'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local node_width = require 'scaled_markdown.core.render.node_width'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local png_size = require 'scaled_markdown.core.image.png_size'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

---@type string[]
local FIXED_PLAY_KEYS = { '<Space>' }
---@type string[]
local FIXED_CLOSE_KEYS = { 'q', '<Esc>' }
local PLAY_DESCRIPTION = 'Play or pause the full screen picture'
local CLOSE_DESCRIPTION = 'Leave the full screen picture'
local MOVE_LEFT_DESCRIPTION = 'Show more of the full screen picture on its left'
local MOVE_RIGHT_DESCRIPTION =
  'Show more of the full screen picture on its right'
local MOVE_UP_DESCRIPTION = 'Show more of the full screen picture above'
local MOVE_DOWN_DESCRIPTION = 'Show more of the full screen picture below'
local ZOOM_IN_DESCRIPTION = 'Show the full screen picture larger'
local ZOOM_OUT_DESCRIPTION = 'Show the full screen picture smaller'
---@type vim.keymap.set.Opts
local KEY_OPTIONS = { nowait = true }
---@type string[]
local CLOSE_EVENTS = { 'BufLeave', 'BufWipeout' }
local FLOAT_HIGHLIGHT = 'NormalFloat:Normal'
local FLOAT_ZINDEX = 60
local MIN_BOTTOM_ROWS = 1
local PAN_UP_KEY = 'k'
local PAN_DOWN_KEY = 'j'
local TRAIL_LENGTH = 16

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
---@return ScreenSizeProps
local function measure_screen(fullscreen)
  return {
    columns = vim.api.nvim_win_get_width(fullscreen.win),
    rows = vim.api.nvim_win_get_height(fullscreen.win),
  }
end

---@param fullscreen FullscreenProps
---@param art ImageArtProps
---@param source ImageSourceProps
local function measure_fit(fullscreen, art, source)
  local view = fullscreen.view
  if not fullscreen_view.is_fitted(view) then return end
  local width = png_size.read(source.path)
  view.fit_columns = art.columns
  view.fit_rows = art.rows
  view.native_columns = width
      and math.ceil(width / terminal_cell_size.resolve().width)
    or nil
end

---@param fullscreen FullscreenProps
local function render(fullscreen)
  if not vim.api.nvim_win_is_valid(fullscreen.win) then return end
  local screen = measure_screen(fullscreen)
  image_placement_registry.clear(fullscreen.buf)
  image_demand.clear(fullscreen.buf)
  local drawing = fullscreen_drawing.resolve(fullscreen, screen)
  local frame = fullscreen_view.frame(fullscreen.view, screen)
  local request =
    fullscreen_drawing.build_request(fullscreen, frame, screen, drawing)
  local drawn_art = image_service.request(request)
  if drawn_art then
    measure_fit(fullscreen, drawn_art, drawing.source)
    fullscreen.drawn_level = fullscreen.view.level
    fullscreen_drawing.prepare_nearby(fullscreen, screen, drawing)
  end
  local art = drawn_art
    or fullscreen_drawing.find_stand_in(fullscreen, screen, drawing)
    or fullscreen.art
    or image_service.last_drawn(request.source.path)
  fullscreen.art = art or nil
  fullscreen.image_id = art and art.positioned_image_id or nil
  if art then
    local top = node_width.center(screen.rows, art.rows)
    local left = node_width.center(screen.columns, art.columns)
    image_placement_registry.add(fullscreen.buf, {
      row = top,
      col = 0,
      col_offset = left,
      image_id = art.positioned_image_id,
    })
    fullscreen_cells.show(fullscreen.buf, art, top, left)
  end
  positioned_image_painter.schedule()
end

---@param fullscreen FullscreenProps
---@param view FullscreenViewProps?
local function show(fullscreen, view)
  if not view or fullscreen.picture.motion then return end
  local trail = fullscreen.trail
  trail[#trail + 1] = view
  if #trail > TRAIL_LENGTH then table.remove(trail, 1) end
  fullscreen.view = view
  render(fullscreen)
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

---@param configured_key string|false|nil
---@param fixed_keys string[]
---@return string[]
local function with_configured_key(configured_key, fixed_keys)
  if not configured_key then return fixed_keys end
  return vim.list_extend({ configured_key }, fixed_keys)
end

---@param fullscreen FullscreenProps
---@param keymap BufferKeymapProps
local function register_keys(fullscreen, keymap)
  local keys = config_store.get().images.keys --[[@as ImageKeysProps]]
  for _, key in ipairs(with_configured_key(keys.play, FIXED_PLAY_KEYS)) do
    buffer_keymap.map(keymap, key, PLAY_DESCRIPTION, function()
      if fullscreen.image_id then
        animation_player.toggle(fullscreen.image_id)
      end
    end, KEY_OPTIONS)
  end
  for _, key in ipairs(with_configured_key(keys.fullscreen, FIXED_CLOSE_KEYS)) do
    buffer_keymap.map(
      keymap,
      key,
      CLOSE_DESCRIPTION,
      picture_fullscreen.close,
      KEY_OPTIONS
    )
  end
end

---@param fullscreen FullscreenProps
---@param keymap BufferKeymapProps
---@param key string|false|nil
---@param description string
---@param change fun(view: FullscreenViewProps, count: integer, screen: ScreenSizeProps): FullscreenViewProps?
local function map_view_key(fullscreen, keymap, key, description, change)
  if not key then return end
  buffer_keymap.map(keymap, key, description, function()
    local screen = measure_screen(fullscreen)
    show(fullscreen, change(fullscreen.view, vim.v.count1, screen))
  end, KEY_OPTIONS)
end

---@param fullscreen FullscreenProps
---@param keymap BufferKeymapProps
---@param key string|false|nil
---@param description string
---@param columns integer
---@param rows integer
local function map_move_key(fullscreen, keymap, key, description, columns, rows)
  map_view_key(
    fullscreen,
    keymap,
    key,
    description,
    function(view, count, screen)
      return fullscreen_view.move(view, columns * count, rows * count, screen)
    end
  )
end

---@param fullscreen FullscreenProps
---@param keymap BufferKeymapProps
local function register_view_keys(fullscreen, keymap)
  local images = config_store.get().images --[[@as ImagesProps]]
  local keys = images.keys --[[@as ImageKeysProps]]
  local step = picture_pan.STEP_COLUMNS
  local step_rows = fullscreen_drawing.STEP_ROWS
  map_move_key(
    fullscreen,
    keymap,
    keys.pan_left,
    MOVE_LEFT_DESCRIPTION,
    -step,
    0
  )
  map_move_key(
    fullscreen,
    keymap,
    keys.pan_right,
    MOVE_RIGHT_DESCRIPTION,
    step,
    0
  )
  map_move_key(
    fullscreen,
    keymap,
    PAN_UP_KEY,
    MOVE_UP_DESCRIPTION,
    0,
    -step_rows
  )
  map_move_key(
    fullscreen,
    keymap,
    PAN_DOWN_KEY,
    MOVE_DOWN_DESCRIPTION,
    0,
    step_rows
  )
  map_view_key(
    fullscreen,
    keymap,
    keys.zoom_in,
    ZOOM_IN_DESCRIPTION,
    function(view, count, screen)
      return fullscreen_view.zoom(view, count, screen)
    end
  )
  map_view_key(
    fullscreen,
    keymap,
    keys.zoom_out,
    ZOOM_OUT_DESCRIPTION,
    function(view, count, screen)
      return fullscreen_view.zoom(view, -count, screen)
    end
  )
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
      fullscreen.view = fullscreen_view.new()
      fullscreen.drawn_level = nil
      fullscreen.trail = {}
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
  local fullscreen = {
    buf = buf,
    win = win,
    picture = picture,
    view = fullscreen_view.new(),
    trail = {},
  }
  current = fullscreen
  fill_lines(fullscreen, config.height)
  local keymap = buffer_keymap.new(buf)
  register_keys(fullscreen, keymap)
  register_view_keys(fullscreen, keymap)
  register_autocmds(fullscreen)
  buffer_state_store.mark_attached(buf)
  buffer_renderer_registry.set(buf, function() render(fullscreen) end)
  render(fullscreen)
end

return picture_fullscreen
