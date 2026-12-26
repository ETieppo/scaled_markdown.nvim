local fullscreen_view = require 'scaled_markdown.core.image.fullscreen_view'
local image_service = require 'scaled_markdown.core.image.image_service'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local png_size = require 'scaled_markdown.core.image.png_size'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local MAX_SCALE = 4
local SCALE_STEP = 0.25
local STEP_ROWS = 4
---@type [integer, integer][]
local NEXT_MOVES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
---@type [integer, integer][]
local FURTHER_MOVES = { { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 } }

---@class FullscreenDrawingProps
---@field source ImageSourceProps
---@field is_redrawn boolean

---@class FullscreenProps
---@field buf integer
---@field win integer
---@field picture PlacedPictureProps
---@field view FullscreenViewProps
---@field drawn_level? integer
---@field trail FullscreenViewProps[]
---@field art? ImageArtProps
---@field image_id? integer

---@class fullscreen_drawing
---@field STEP_ROWS integer
local fullscreen_drawing = { STEP_ROWS = STEP_ROWS }

---@param fullscreen FullscreenProps
---@param screen ScreenSizeProps
---@return FullscreenDrawingProps
function fullscreen_drawing.resolve(fullscreen, screen)
  local picture = fullscreen.picture
  local enlarge = picture.enlarge
  if not enlarge then return { source = picture.source, is_redrawn = false } end
  local width, height = png_size.read(picture.source.path)
  if not width or not height then
    return { source = picture.source, is_redrawn = true }
  end
  local cell_size = terminal_cell_size.resolve()
  local scale = math.min(
    screen.columns * cell_size.width / width,
    screen.rows * cell_size.height / height,
    MAX_SCALE
  )
  scale = math.max(SCALE_STEP, math.floor(scale / SCALE_STEP) * SCALE_STEP)
  local source = scale ~= 1 and enlarge(fullscreen.buf, scale) or nil
  return { source = source or picture.source, is_redrawn = true }
end

---@param fullscreen FullscreenProps
---@param frame FullscreenFrameProps?
---@param screen ScreenSizeProps
---@param drawing FullscreenDrawingProps
---@return ImageRequestProps
function fullscreen_drawing.build_request(fullscreen, frame, screen, drawing)
  local motion = fullscreen.picture.motion
  local fitted_columns = not drawing.is_redrawn and screen.columns or nil
  return {
    buf = fullscreen.buf,
    source = drawing.source,
    max_columns = frame and frame.columns or screen.columns,
    max_rows = frame and frame.rows or screen.rows,
    width_columns = frame and frame.width_columns or fitted_columns,
    pan = frame and frame.pan,
    slice = frame and frame.slice,
    stretch = frame and frame.stretch,
    is_drawing = fullscreen.picture.is_drawing,
    roam_rows = frame and screen.rows or nil,
    motion = motion and {
      loop = motion.loop,
      autoplay = true,
      muted = motion.muted,
      is_fullscreen = true,
    } or nil,
  }
end

---@param frames FullscreenFrameProps[]
---@param view FullscreenViewProps
---@param moves [integer, integer][]
---@param screen ScreenSizeProps
local function add_moved_frames(frames, view, moves, screen)
  for _, move in ipairs(moves) do
    local moved = fullscreen_view.move(
      view,
      move[1] * picture_pan.STEP_COLUMNS,
      move[2] * STEP_ROWS,
      screen
    )
    frames[#frames + 1] = moved and fullscreen_view.frame(moved, screen)
  end
end

---@param view FullscreenViewProps
---@param screen ScreenSizeProps
---@return FullscreenFrameProps[]
local function list_nearby_frames(view, screen)
  ---@type FullscreenViewProps[]
  local zoomed_views = {}
  for _, steps in ipairs(picture_zoom.NEARBY_STEPS) do
    zoomed_views[#zoomed_views + 1] = fullscreen_view.zoom(view, steps, screen)
  end
  ---@type FullscreenFrameProps[]
  local frames = {}
  for _, zoomed in ipairs(zoomed_views) do
    frames[#frames + 1] = fullscreen_view.preview(zoomed, view.level, screen)
  end
  add_moved_frames(frames, view, NEXT_MOVES, screen)
  for _, zoomed in ipairs(zoomed_views) do
    frames[#frames + 1] = fullscreen_view.frame(zoomed, screen)
  end
  add_moved_frames(frames, view, FURTHER_MOVES, screen)
  return frames
end

---@param fullscreen FullscreenProps
---@param screen ScreenSizeProps
---@param drawing FullscreenDrawingProps
function fullscreen_drawing.prepare_nearby(fullscreen, screen, drawing)
  local view = fullscreen.view
  if fullscreen.picture.motion or not view.fit_columns then return end
  for _, frame in ipairs(list_nearby_frames(view, screen)) do
    image_service.prepare(
      fullscreen_drawing.build_request(fullscreen, frame, screen, drawing)
    )
  end
end

---@param fullscreen FullscreenProps
---@param screen ScreenSizeProps
---@param drawing FullscreenDrawingProps
---@return ImageArtProps?
local function request_preview(fullscreen, screen, drawing)
  local drawn_level = fullscreen.drawn_level
  local frame = drawn_level
    and fullscreen_view.preview(fullscreen.view, drawn_level, screen)
  if not frame then return nil end
  return image_service.request(
    fullscreen_drawing.build_request(fullscreen, frame, screen, drawing)
  ) or nil
end

---@param fullscreen FullscreenProps
---@param screen ScreenSizeProps
---@param drawing FullscreenDrawingProps
---@return ImageArtProps?
local function find_recent(fullscreen, screen, drawing)
  local trail, drawn_level = fullscreen.trail, fullscreen.drawn_level
  for index = #trail, 1, -1 do
    local view = trail[index]
    ---@type FullscreenFrameProps[]
    local frames = { fullscreen_view.frame(view, screen) }
    frames[#frames + 1] = drawn_level
      and fullscreen_view.preview(view, drawn_level, screen)
    for _, frame in ipairs(frames) do
      local art = image_service.find(
        fullscreen_drawing.build_request(fullscreen, frame, screen, drawing)
      )
      if art then return art end
    end
  end
  return nil
end

---@param fullscreen FullscreenProps
---@param screen ScreenSizeProps
---@param drawing FullscreenDrawingProps
---@return ImageArtProps?
function fullscreen_drawing.find_stand_in(fullscreen, screen, drawing)
  return request_preview(fullscreen, screen, drawing)
    or find_recent(fullscreen, screen, drawing)
end

return fullscreen_drawing
