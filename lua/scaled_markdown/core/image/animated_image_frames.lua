local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local png_frames = require 'scaled_markdown.core.image.png_frames'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'

local MAX_FRAMES = 300
local MAX_ANIMATION_PIXELS = 48 * 1000 * 1000
local DEFAULT_DELAY_MS = 100
local MIN_DECLARED_DELAY_CENTISECONDS = 2
local DELAYS_FILE = 'delays.txt'
local PNG_TARGET = 'png:'
local SIXEL_TARGET = 'sixel:'

---@class animated_image_frames
local animated_image_frames = {}

---@param directory string
---@param frame_count integer
---@return integer[]
local function read_delays(directory, frame_count)
  ---@type integer[]
  local delays = {}
  for line in
    (file_reader.read(vim.fs.joinpath(directory, DELAYS_FILE)) or ''):gmatch '%d+'
  do
    local centiseconds = tonumber(line) --[[@as integer]]
    delays[#delays + 1] = centiseconds < MIN_DECLARED_DELAY_CENTISECONDS
        and DEFAULT_DELAY_MS
      or centiseconds * 10
  end
  for index = #delays + 1, frame_count do
    delays[index] = DEFAULT_DELAY_MS
  end
  return delays
end

---@param props MotionEncodeProps
---@return NumberedFilesProps
local function frame_files(props)
  return props.image_id and png_frames.FILES or frame_encoding.SIXEL_FRAME_FILES
end

---@param props MotionEncodeProps
---@param directory string
---@return FrameChunkProps?
local function collect_animation(props, directory)
  ---@type string[]
  local frames = {}
  local total_bytes = 0
  for _, path in ipairs(numbered_files.list(frame_files(props), directory)) do
    local frame = file_reader.read(path)
    if not frame then return nil end
    if props.image_id then frame = png_frames.build(frame, props) end
    total_bytes = total_bytes + #frame
    if total_bytes > frame_encoding.MAX_TOTAL_BYTES then break end
    frames[#frames + 1] = frame
  end
  if #frames < 2 then return nil end
  return { frames = frames, delays_ms = read_delays(directory, #frames) }
end

---@param props MotionEncodeProps
---@return string
local function animation_input(props)
  return ('%s:%s[0-%d]'):format(props.reader, props.path, MAX_FRAMES - 1)
end

---@param props MotionEncodeProps
---@return string[]
local function build_measure_command(props)
  local command = magick_limits.limited_command(props.magick, 'identify')
  vim.list_extend(
    command,
    { '-ping', '-format', '%W %H\n', animation_input(props) }
  )
  return command
end

---@param props MotionEncodeProps
---@param directory string
---@return string[]
local function build_animation_command(props, directory)
  local command = magick_limits.limited_command(props.magick)
  vim.list_extend(command, {
    '-background',
    props.background,
    animation_input(props),
    '-coalesce',
  })
  vim.list_extend(command, frame_encoding.frame_options(props))
  vim.list_extend(command, {
    '-format',
    '%T\n',
    '-write',
    'info:' .. vim.fs.joinpath(directory, DELAYS_FILE),
    '+adjoin',
    (props.image_id and PNG_TARGET or SIXEL_TARGET)
      .. numbered_files.template_path(frame_files(props), directory),
  })
  return command
end

---@param output string
---@return integer pixel_count
---@return integer frame_count
local function measure(output)
  local pixel_count = 0
  local frame_count = 0
  for width, height in output:gmatch '(%d+) (%d+)' do
    pixel_count = pixel_count + tonumber(width) * tonumber(height)
    frame_count = frame_count + 1
  end
  return pixel_count, frame_count
end

---@param props MotionEncodeProps
---@param on_done fun(chunk: FrameChunkProps?, failure: string?)
function animated_image_frames.encode(props, on_done)
  local measure_command = build_measure_command(props)
  conversion_process.run(measure_command, function(measured)
    if measured.code ~= 0 then
      on_done(nil, conversion_warning.describe(measure_command, measured))
      return
    end
    local pixel_count, frame_count = measure(measured.stdout or '')
    if frame_count < 2 or pixel_count > MAX_ANIMATION_PIXELS then
      on_done(nil, nil)
      return
    end
    local directory = temporary_directory.create()
    local command = build_animation_command(props, directory)
    conversion_process.run(command, function(result)
      local chunk = result.code == 0 and collect_animation(props, directory)
        or nil
      local failure = result.code ~= 0
          and conversion_warning.describe(command, result)
        or nil
      temporary_directory.remove(directory)
      on_done(chunk, failure)
    end)
  end)
end

return animated_image_frames
