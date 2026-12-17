local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local animation_player = require 'scaled_markdown.core.image.animation_player'
local cache_key = require 'scaled_markdown.core.cache.cache_key'
local config_store = require 'scaled_markdown.core.config.config_store'
local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local cut_source = require 'scaled_markdown.core.image.cut_source'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local ffmpeg_input = require 'scaled_markdown.core.image.ffmpeg_input'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_size = require 'scaled_markdown.core.image.image_size'
local image_source = require 'scaled_markdown.core.image.image_source'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local placeholder_converter =
  require 'scaled_markdown.core.image.placeholder_converter'
local sixel_converter = require 'scaled_markdown.core.image.sixel_converter'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'

local POSTER_FILE = 'poster.png'
local POSTER_READER = 'png'
local TRANSPARENT = 'none'
local RESIZE_SETTLE_MS = 150
local LABEL_OUTCOME = 'keeps its label'
local PENDING_RESULT = nil
---@type table<GraphicsProtocolEnum, ImageConverterProps>
local CONVERTER_BY_PROTOCOL = {
  [GRAPHICS_PROTOCOL_ENUM.SIXEL] = sixel_converter --[[@as ImageConverterProps]],
  [GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER] = placeholder_converter --[[@as ImageConverterProps]],
}

---@class ImageConverterProps
---@field build_command fun(source: ImageSourceProps, box: ImageBoxProps, cell_size: CellSizeProps, directory: string, colors?: string): string[]
---@field register fun(directory: string, cell_size: CellSizeProps, is_moving?: boolean): ImageArtProps?

---@class ImageRequestProps
---@field buf? integer
---@field source ImageSourceProps
---@field max_columns integer
---@field max_rows integer
---@field width_columns? integer
---@field height_pixels? number
---@field slice? ImageSliceProps
---@field pan? ImagePanProps
---@field motion? MotionProps
---@field is_drawing? boolean
---@field is_transparent? boolean
---@field roam_rows? integer
---@field stretch? ImageStretchProps

---@class ImageConversionProps
---@field key string
---@field request ImageRequestProps
---@field box ImageBoxProps
---@field cell_size CellSizeProps
---@field converter ImageConverterProps
---@field is_ahead? boolean

---@class image_service
local image_service = {}

---@type table<string, boolean>
local pending_keys = {}
---@type table<string, string>
local drawn_key_by_id = {}
---@type (fun())?
local ready_listener = nil

---@param path string
---@param slice ImageSliceProps?
---@return string
local function drawn_id(path, slice)
  return cache_key.join { path, image_size.slice_key(slice) }
end

---@return ImagesProps
local function images_config()
  return config_store.get().images --[[@as ImagesProps]]
end

---@param path string
---@return boolean
function image_service.can_draw(path)
  return not image_source.is_video(path)
    or executable_lookup.exists_cached(images_config().ffmpeg)
end

---@return boolean
function image_service.is_available()
  return magick_source.is_available()
    and CONVERTER_BY_PROTOCOL[terminal_capability.protocol()] ~= nil
end

---@return ImageConverterProps
local function resolve_converter()
  return CONVERTER_BY_PROTOCOL[terminal_capability.protocol()]
    or CONVERTER_BY_PROTOCOL[GRAPHICS_PROTOCOL_ENUM.SIXEL]
end

---@param source ImageSourceProps
---@return boolean
local function changed_meanwhile(source)
  local version = image_source.version(source.path)
  return version ~= nil and version ~= source.version
end

local function report_ready()
  if ready_listener then ready_listener() end
end

---@param request ImageRequestProps
---@return boolean
local function is_moving(request)
  if not request.motion or not images_config().animate then return false end
  return terminal_capability.protocol()
      ~= GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    or terminal_capability.edits_frames()
end

---@param key string
---@param request ImageRequestProps
---@param art ImageArtProps
local function animate(key, request, art)
  local images = images_config()
  image_animator.start {
    key = key,
    art = art,
    motion = request.motion --[[@as MotionProps]],
    encode = {
      path = request.source.path,
      reader = request.source.reader,
      is_video = image_source.is_video(request.source.path),
      is_jpeg = terminal_capability.shows_jpeg(),
      image_id = art.transmitted_image_id,
      width = art.width,
      height = art.height,
      background = art.transmitted_image_id and TRANSPARENT
        or terminal_image_background.resolve(),
      magick = images.command,
      ffmpeg = images.ffmpeg --[[@as string]],
      video_frame_rate = images.video_frame_rate --[[@as number]],
    },
    on_ready = report_ready,
  }
end

---@param source ImageSourceProps
---@param poster string
---@return string[]
local function build_poster_command(source, poster)
  local command = ffmpeg_input.quiet_command(images_config().ffmpeg)
  vim.list_extend(command, ffmpeg_input.arguments(source.reader, source.path))
  vim.list_extend(command, { '-frames:v', '1', poster })
  return command
end

---@param conversion ImageConversionProps
---@param source ImageSourceProps
---@param box ImageBoxProps
---@param directory string
---@return string[][]
local function build_commands(conversion, source, box, directory)
  ---@type string[][]
  local commands = {}
  if image_source.is_video(source.path) then
    local poster = vim.fs.joinpath(directory, POSTER_FILE)
    commands[1] = build_poster_command(source, poster)
    source = { path = poster, reader = POSTER_READER, version = source.version }
  end
  commands[#commands + 1] = conversion.converter.build_command(
    source,
    box,
    conversion.cell_size,
    directory,
    conversion.request.motion and frame_encoding.SIXEL_COLORS or nil
  )
  return commands
end

---@param conversion ImageConversionProps
---@param on_ready fun(source: ImageSourceProps, box: ImageBoxProps)
local function resolve_source(conversion, on_ready)
  local request, box = conversion.request, conversion.box
  local source = request.source
  local is_still = not request.motion and not image_source.is_video(source.path)
  if is_still and cut_source.is_worth_a_copy(source, box) then
    cut_source.resolve(source, box, on_ready, conversion.is_ahead)
  else
    on_ready(source, box)
  end
end

---@param conversion ImageConversionProps
---@param directory string
---@param command string[]
---@param result vim.SystemCompleted
local function finish(conversion, directory, command, result)
  local request, box = conversion.request, conversion.box
  pending_keys[conversion.key] = nil
  if conversion.converter ~= resolve_converter() then
    temporary_directory.remove(directory)
    return
  end
  local moves = is_moving(request)
  local art = result.code == 0
    and conversion.converter.register(directory, conversion.cell_size, moves)
  if art then
    art.box = box
    image_cache.store(conversion.key, art)
    if moves then animate(conversion.key, request, art) end
  elseif not changed_meanwhile(request.source) then
    image_cache.store_failure(box)
    conversion_warning.report(
      request.source.path,
      LABEL_OUTCOME,
      conversion_warning.describe(command, result)
    )
  end
  temporary_directory.remove(directory)
end

---@param conversion ImageConversionProps
---@param on_done fun()
local function convert(conversion, on_done)
  local directory = temporary_directory.create()
  resolve_source(conversion, function(source, box)
    local commands = build_commands(conversion, source, box, directory)
    conversion_process.run_all(commands, function(command, result)
      finish(conversion, directory, command, result)
      on_done()
      report_ready()
    end)
  end)
end

---@param conversion ImageConversionProps
---@return boolean
local function is_resized(conversion)
  local request, box = conversion.request, conversion.box
  local drawn = image_service.last_drawn(request.source.path, request.slice)
  local drawn_box = drawn and drawn.box
  if not drawn_box then return drawn ~= nil end
  return drawn_box.width ~= box.width or drawn_box.height ~= box.height
end

---@param conversion ImageConversionProps
local function start(conversion)
  local key, request = conversion.key, conversion.request
  pending_keys[key] = true
  ---@type ConversionJobProps
  local job = {
    is_wanted = function()
      return request.buf == nil or image_demand.includes(key)
    end,
    run = function(on_done) convert(conversion, on_done) end,
    on_dropped = function() pending_keys[key] = nil end,
  }
  if is_resized(conversion) then
    vim.defer_fn(function() conversion_queue.add(job) end, RESIZE_SETTLE_MS)
  else
    conversion_queue.add(job)
  end
end

---@param request ImageRequestProps
---@return ImageConversionProps
local function resolve_conversion(request)
  local cell_size = terminal_cell_size.resolve()
  local box = image_size.resolve_box(request, cell_size)
  local key = image_cache.resolve_key(box)
  if request.buf then image_demand.add(request.buf, key) end
  return {
    key = key,
    request = request,
    box = box,
    cell_size = cell_size,
    converter = resolve_converter(),
  }
end

---@param request ImageRequestProps
---@return ImageArtProps|false|nil
function image_service.request(request)
  local conversion = resolve_conversion(request)
  local key = conversion.key
  local art = image_cache.lookup(key)
  if art then
    drawn_key_by_id[drawn_id(request.source.path, request.slice)] = key
  end
  if art ~= nil then return art end
  if not pending_keys[key] then start(conversion) end
  return PENDING_RESULT
end

---@param request ImageRequestProps
---@return boolean is_ready
function image_service.prepare(request)
  local conversion = resolve_conversion(request)
  local key = conversion.key
  if image_cache.lookup(key) ~= nil then return true end
  conversion.is_ahead = true
  if not pending_keys[key] then start(conversion) end
  return false
end

---@param request ImageRequestProps
---@return ImageArtProps?
function image_service.find(request)
  local box = image_size.resolve_box(request, terminal_cell_size.resolve())
  return image_cache.lookup(image_cache.resolve_key(box)) or nil
end

---@param path string
---@param slice? ImageSliceProps
---@return ImageArtProps?
function image_service.last_drawn(path, slice)
  local key = drawn_key_by_id[drawn_id(path, slice)]
  return key and image_cache.lookup(key) or nil
end

---@param listener fun()
function image_service.set_ready_listener(listener) ready_listener = listener end

function image_service.clear_cache()
  image_cache.clear()
  drawn_key_by_id = {}
  executable_lookup.clear_cache()
  animation_player.reset()
  conversion_warning.reset()
end

return image_service
