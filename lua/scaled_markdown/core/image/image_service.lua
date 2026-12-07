local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local animation_player = require 'scaled_markdown.core.image.animation_player'
local config_store = require 'scaled_markdown.core.config.config_store'
local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_size = require 'scaled_markdown.core.image.image_size'
local image_source = require 'scaled_markdown.core.image.image_source'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local sixel_converter = require 'scaled_markdown.core.image.sixel_converter'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local POSTER_FILE = 'poster.png'
local POSTER_READER = 'png'
local RESIZE_SETTLE_MS = 150
local LABEL_OUTCOME = 'keeps its label'
local PENDING_RESULT = nil

---@class ImageRequestProps
---@field buf? integer
---@field source ImageSourceProps
---@field max_columns integer
---@field max_rows integer
---@field width_columns? integer
---@field height_pixels? number
---@field motion? MotionProps

---@class image_service
local image_service = {}

---@type table<string, boolean>
local pending_keys = {}
---@type table<string, string>
local drawn_key_by_path = {}
---@type table<string, boolean>
local is_executable_by_command = {}
---@type (fun())?
local ready_listener = nil

---@return ImagesProps
local function images_config()
  return config_store.get().images --[[@as ImagesProps]]
end

---@param command string
---@return boolean
local function is_executable(command)
  if is_executable_by_command[command] == nil then
    is_executable_by_command[command] = vim.fn.executable(command) == 1
  end
  return is_executable_by_command[command]
end

---@param path string
---@return boolean
function image_service.can_draw(path)
  return not image_source.is_video(path)
    or is_executable(images_config().ffmpeg)
end

---@return boolean
function image_service.is_available()
  local images = images_config()
  return images.enabled == true
    and terminal_capability.protocol() == GRAPHICS_PROTOCOL_ENUM.SIXEL
    and is_executable(images.command)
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

---@param key string
---@param request ImageRequestProps
---@param art ImageArtProps
local function animate(key, request, art)
  local images = images_config()
  if not request.motion or not images.animate then return end
  image_animator.start {
    key = key,
    art = art,
    motion = request.motion,
    encode = {
      path = request.source.path,
      reader = request.source.reader,
      is_video = image_source.is_video(request.source.path),
      width = art.width,
      height = art.height,
      background = terminal_image_background.resolve(),
      magick = images.command,
      ffmpeg = images.ffmpeg --[[@as string]],
    },
    on_ready = report_ready,
  }
end

---@param source ImageSourceProps
---@param poster string
---@return string[]
local function build_poster_command(source, poster)
  return {
    images_config().ffmpeg,
    '-v',
    'error',
    '-protocol_whitelist',
    'file',
    '-f',
    source.reader,
    '-i',
    source.path,
    '-frames:v',
    '1',
    poster,
  }
end

---@param key string
---@param request ImageRequestProps
---@param box ImageBoxProps
---@param cell_size CellSizeProps
---@param on_done fun()
local function convert(key, request, box, cell_size, on_done)
  local source = request.source
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, 'p')

  ---@param command string[]
  ---@param result vim.SystemCompleted
  local function finish(command, result)
    pending_keys[key] = nil
    local art = result.code == 0
      and sixel_converter.register(directory, cell_size)
    if art then
      art.box = box
      image_cache.store(key, art)
      animate(key, request, art)
    elseif not changed_meanwhile(source) then
      image_cache.store_failure(box)
      conversion_warning.report(
        source.path,
        LABEL_OUTCOME,
        conversion_warning.describe(command, result)
      )
    end
    vim.fn.delete(directory, 'rf')
    on_done()
    report_ready()
  end

  ---@param command string[]
  ---@param on_success fun(command: string[], result: vim.SystemCompleted)
  local function run(command, on_success)
    process_runner.run_async(
      command,
      { text = false, timeout = magick_limits.TIMEOUT_MS },
      vim.schedule_wrap(
        ---@param result vim.SystemCompleted
        function(result)
          local on_exit = result.code == 0 and on_success or finish
          on_exit(command, result)
        end
      )
    )
  end

  ---@param picture_source ImageSourceProps
  local function convert_picture(picture_source)
    local command = sixel_converter.build_command(
      picture_source,
      box,
      cell_size,
      directory,
      request.motion and frame_encoding.SIXEL_COLORS or nil
    )
    run(command, finish)
  end

  if not image_source.is_video(source.path) then
    convert_picture(source)
    return
  end
  local poster = vim.fs.joinpath(directory, POSTER_FILE)
  run(
    build_poster_command(source, poster),
    function()
      convert_picture {
        path = poster,
        reader = POSTER_READER,
        version = source.version,
      }
    end
  )
end

---@param key string
---@param request ImageRequestProps
---@param box ImageBoxProps
---@param cell_size CellSizeProps
local function start(key, request, box, cell_size)
  pending_keys[key] = true
  ---@type ConversionJobProps
  local job = {
    is_wanted = function()
      return request.buf == nil or image_demand.includes(key)
    end,
    run = function(on_done) convert(key, request, box, cell_size, on_done) end,
    on_dropped = function() pending_keys[key] = nil end,
  }
  if image_service.last_drawn(request.source.path) then
    vim.defer_fn(function() conversion_queue.add(job) end, RESIZE_SETTLE_MS)
  else
    conversion_queue.add(job)
  end
end

---@param request ImageRequestProps
---@return ImageArtProps|false|nil
function image_service.request(request)
  local cell_size = terminal_cell_size.resolve()
  local box = image_size.resolve_box(request, cell_size)
  local key = image_cache.resolve_key(box)
  local art = image_cache.lookup(key)
  if request.buf then image_demand.add(request.buf, key) end
  if art then drawn_key_by_path[request.source.path] = key end
  if art ~= nil then return art end
  if not pending_keys[key] then start(key, request, box, cell_size) end
  return PENDING_RESULT
end

---@param path string
---@return ImageArtProps?
function image_service.last_drawn(path)
  local key = drawn_key_by_path[path]
  return key and image_cache.lookup(key) or nil
end

---@param listener fun()
function image_service.set_ready_listener(listener) ready_listener = listener end

function image_service.clear_cache()
  image_cache.clear()
  drawn_key_by_path = {}
  is_executable_by_command = {}
  animation_player.reset()
  conversion_warning.reset()
end

return image_service
