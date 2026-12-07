local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local config_store = require 'scaled_markdown.core.config.config_store'
local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_source = require 'scaled_markdown.core.image.image_source'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local CSS_PIXELS_PER_COLUMN = 10
local CSS_PIXELS_PATTERN = '^%s*(%d+%.?%d*)%s*p?x?%s*$'
local VECTOR_DENSITY = '288'
---@type table<string, boolean>
local VECTOR_READERS = { rsvg = true, svgz = true }
local FIRST_FRAME_SUFFIX = '[0]'
---@type string[]
local RESOURCE_LIMITS = {
  '-limit',
  'disk',
  '1GiB',
  '-limit',
  'width',
  '16KP',
  '-limit',
  'height',
  '16KP',
  '-limit',
  'area',
  '128MP',
  '-limit',
  'time',
  '60',
}
local CONVERSION_TIMEOUT_MS = 60000
local RESIZE_SETTLE_MS = 150
local LABEL_OUTCOME = 'keeps its label'
local CACHE_CAPACITY = 64
local CACHE_BYTE_BUDGET = 128 * 1024 * 1024
local WHOLE_IMAGE_FILE = 'whole.six'
local STRIP_FILES = 'strip-%04d.six'
local STRIP_FILE_PATTERN = '^strip%-%d+%.six$'
local SIXEL_COLORS = '256'
local RASTER_ATTRIBUTES_PATTERN = '^\27P[%d;]*q"%d+;%d+;(%d+);(%d+)'
local KEY_SEPARATOR = '\31'
local PENDING_RESULT = nil
local FAILED_RESULT = false
local FILL_MODE = 'fill'
local SHRINK_MODE = 'shrink'

---@class ImageArtProps
---@field positioned_image_id integer
---@field columns integer
---@field rows integer
---@field byte_count integer
---@field width integer
---@field height integer
---@field box? ImageBoxProps

---@class ImageBoxProps
---@field source_key string
---@field mode string
---@field width integer
---@field height integer

---@class ImageRequestProps
---@field buf? integer
---@field source ImageSourceProps
---@field max_columns integer
---@field max_rows integer
---@field width_columns? integer
---@field height_pixels? number

---@class image_service
local image_service = {}

---@type table<string, ImageArtProps|false>
local cached_art_by_key = {}
---@type table<string, integer>
local last_use_by_key = {}
local use_counter = 0
local cached_count = 0
local cached_bytes = 0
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

---@return boolean
function image_service.is_available()
  local images = images_config()
  return images.enabled == true
    and terminal_capability.protocol() == GRAPHICS_PROTOCOL_ENUM.SIXEL
    and is_executable(images.command)
end

---@param value string?
---@param max_columns integer
---@return integer?
function image_service.parse_width(value, max_columns)
  if not value then return nil end
  local percent = value:match '^%s*(%d+%.?%d*)%s*%%%s*$'
  if percent then
    return math.max(1, math.floor(max_columns * tonumber(percent) / 100))
  end
  local pixels = value:match(CSS_PIXELS_PATTERN)
  if not pixels then return nil end
  return math.max(1, math.floor(tonumber(pixels) / CSS_PIXELS_PER_COLUMN + 0.5))
end

---@param value string?
---@return number?
function image_service.parse_height(value)
  local pixels = tonumber((value or ''):match(CSS_PIXELS_PATTERN))
  return pixels and pixels > 0 and pixels or nil
end

---@param request ImageRequestProps
---@param cell_size CellSizeProps
---@return integer
local function resolve_height(request, cell_size)
  local max_height = request.max_rows * cell_size.height
  if not request.height_pixels then return max_height end
  local height = request.height_pixels * cell_size.width / CSS_PIXELS_PER_COLUMN
  return math.min(max_height, math.max(1, math.floor(height + 0.5)))
end

---@param request ImageRequestProps
---@param cell_size CellSizeProps
---@return ImageBoxProps
local function resolve_box(request, cell_size)
  local columns =
    math.min(request.width_columns or math.huge, request.max_columns)
  local is_sized = request.width_columns or request.height_pixels
  local mode = is_sized and FILL_MODE or SHRINK_MODE
  return {
    source_key = table.concat({
      request.source.path,
      request.source.version,
      mode,
      cell_size.width,
      cell_size.height,
      terminal_image_background.resolve(),
    }, KEY_SEPARATOR),
    mode = mode,
    width = columns * cell_size.width,
    height = resolve_height(request, cell_size),
  }
end

---@param request ImageRequestProps
---@param box ImageBoxProps
---@param cell_size CellSizeProps
---@param directory string
---@return string[]
local function build_command(request, box, cell_size, directory)
  local path = request.source.path
  local is_sized = box.mode == FILL_MODE
  local geometry = ('%dx%d'):format(box.width, box.height)
  if not is_sized then geometry = geometry .. '>' end
  ---@type string[]
  local command = { images_config().command }
  vim.list_extend(command, RESOURCE_LIMITS)
  if is_sized and VECTOR_READERS[request.source.reader] then
    vim.list_extend(command, { '-density', VECTOR_DENSITY })
  end
  vim.list_extend(command, {
    '-background',
    terminal_image_background.resolve(),
    request.source.reader .. ':' .. path .. FIRST_FRAME_SUFFIX,
    '-auto-orient',
    '-flatten',
    '-resize',
    geometry,
    '-colors',
    SIXEL_COLORS,
    '-write',
    'sixel:' .. vim.fs.joinpath(directory, WHOLE_IMAGE_FILE),
    '-crop',
    ('%dx%d'):format(box.width, cell_size.height),
    '+repage',
    '+adjoin',
    'sixel:' .. vim.fs.joinpath(directory, STRIP_FILES),
  })
  return command
end

---@param path string
---@return string?
local function read_file(path)
  local file = io.open(path, 'rb')
  if not file then return nil end
  local content = file:read '*a'
  file:close()
  return content
end

---@param directory string
---@return string[]
local function read_strips(directory)
  ---@type string[]
  local names = {}
  for name in vim.fs.dir(directory) do
    if name:match(STRIP_FILE_PATTERN) then names[#names + 1] = name end
  end
  table.sort(names)
  ---@type string[]
  local strips = {}
  for _, name in ipairs(names) do
    strips[#strips + 1] = read_file(vim.fs.joinpath(directory, name))
  end
  return strips
end

---@param directory string
---@param cell_size CellSizeProps
---@return ImageArtProps|false
local function register(directory, cell_size)
  local payload = read_file(vim.fs.joinpath(directory, WHOLE_IMAGE_FILE))
  local width, height = (payload or ''):match(RASTER_ATTRIBUTES_PATTERN)
  if not width then return FAILED_RESULT end
  local columns = math.ceil(tonumber(width) / cell_size.width)
  local rows = math.ceil(tonumber(height) / cell_size.height)
  local strips = read_strips(directory)
  local byte_count = #payload --[[@as string]]
  for _, strip in ipairs(strips) do
    byte_count = byte_count + #strip
  end
  return {
    positioned_image_id = graphics_image_registry.register_positioned(
      payload --[[@as string]],
      columns,
      rows,
      #strips == rows and strips or nil
    ),
    columns = columns,
    rows = rows,
    byte_count = byte_count,
    width = tonumber(width) --[[@as integer]],
    height = tonumber(height) --[[@as integer]],
  }
end

---@param key string
local function mark_used(key)
  use_counter = use_counter + 1
  last_use_by_key[key] = use_counter
end

---@param key string
local function forget(key)
  local art = cached_art_by_key[key]
  if art == nil then return end
  if art then
    graphics_image_registry.release(art)
    cached_bytes = cached_bytes - art.byte_count
  end
  cached_art_by_key[key] = nil
  last_use_by_key[key] = nil
  cached_count = cached_count - 1
end

---@param kept_key string
local function evict_over_budget(kept_key)
  while cached_count > CACHE_CAPACITY or cached_bytes > CACHE_BYTE_BUDGET do
    ---@type string?
    local oldest_key = nil
    local oldest_use = math.huge
    for key, last_use in pairs(last_use_by_key) do
      if
        key ~= kept_key
        and last_use < oldest_use
        and not image_demand.includes(key)
      then
        oldest_key, oldest_use = key, last_use
      end
    end
    if not oldest_key then return end
    forget(oldest_key)
  end
end

---@param key string
---@param art ImageArtProps|false
local function store(key, art)
  forget(key)
  cached_art_by_key[key] = art
  cached_count = cached_count + 1
  if art then cached_bytes = cached_bytes + art.byte_count end
  mark_used(key)
  evict_over_budget(key)
end

---@param art ImageArtProps
---@param box ImageBoxProps
---@return boolean
local function fits(art, box)
  local drawn_box = art.box
  if not drawn_box or drawn_box.source_key ~= box.source_key then
    return false
  end
  if art.width > box.width or art.height > box.height then return false end
  local fills_width = art.width == drawn_box.width
  local fills_height = art.height == drawn_box.height
  if not fills_width and not fills_height then
    return box.mode == SHRINK_MODE
  end
  return (not fills_width or box.width == drawn_box.width)
    and (not fills_height or box.height == drawn_box.height)
end

---@param box ImageBoxProps
---@return string
local function resolve_key(box)
  local exact_key =
    table.concat({ box.source_key, box.width, box.height }, KEY_SEPARATOR)
  if cached_art_by_key[exact_key] ~= nil then return exact_key end
  if cached_art_by_key[box.source_key] == FAILED_RESULT then
    return box.source_key
  end
  for key, art in pairs(cached_art_by_key) do
    if art and fits(art, box) then return key end
  end
  return exact_key
end

---@param source ImageSourceProps
---@return boolean
local function changed_meanwhile(source)
  local version = image_source.version(source.path)
  return version ~= nil and version ~= source.version
end

---@param key string
---@param request ImageRequestProps
---@param box ImageBoxProps
---@param cell_size CellSizeProps
---@param on_done fun()
local function convert(key, request, box, cell_size, on_done)
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, 'p')
  local command = build_command(request, box, cell_size, directory)
  process_runner.run_async(
    command,
    { text = false, timeout = CONVERSION_TIMEOUT_MS },
    vim.schedule_wrap(
      ---@param result vim.SystemCompleted
      function(result)
        pending_keys[key] = nil
        local art = result.code == 0 and register(directory, cell_size)
        if art then
          art.box = box
          store(key, art)
        elseif not changed_meanwhile(request.source) then
          store(box.source_key, FAILED_RESULT)
          conversion_warning.report(
            request.source.path,
            LABEL_OUTCOME,
            conversion_warning.describe(command, result)
          )
        end
        vim.fn.delete(directory, 'rf')
        on_done()
        if ready_listener then ready_listener() end
      end
    )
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
  local box = resolve_box(request, cell_size)
  local key = resolve_key(box)
  ---@type ImageArtProps|false|nil
  local cached_art = cached_art_by_key[key]
  if
    cached_art
    and not graphics_image_registry.positioned(cached_art.positioned_image_id)
  then
    forget(key)
    return image_service.request(request)
  end
  if request.buf then image_demand.add(request.buf, key) end
  if cached_art ~= nil then
    mark_used(key)
    if cached_art then drawn_key_by_path[request.source.path] = key end
    return cached_art
  end
  if not pending_keys[key] then start(key, request, box, cell_size) end
  return PENDING_RESULT
end

---@param path string
---@return ImageArtProps?
function image_service.last_drawn(path)
  local key = drawn_key_by_path[path]
  local art = key and cached_art_by_key[key]
  if
    not art or not graphics_image_registry.positioned(art.positioned_image_id)
  then
    return nil
  end
  mark_used(key --[[@as string]])
  return art
end

---@param listener fun()
function image_service.set_ready_listener(listener) ready_listener = listener end

function image_service.clear_cache()
  for key in pairs(cached_art_by_key) do
    forget(key)
  end
  drawn_key_by_path = {}
  is_executable_by_command = {}
  conversion_warning.reset()
end

---@return integer count
---@return integer bytes
function image_service.cache_usage() return cached_count, cached_bytes end

return image_service
