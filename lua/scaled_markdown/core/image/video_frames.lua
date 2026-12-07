local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local ffmpeg_input = require 'scaled_markdown.core.image.ffmpeg_input'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'

local SOURCE_FILES = 'src-%04d.png'
local SOURCE_FILE_PATTERN = '^src%-%d+%.png$'
local MAX_ENCODERS = 8
local BATCH_FRAMES = 3
local MISSING_FRAMES_FAILURE = 'converted frames are missing'
local FRAME_FORMAT = 'six'
local FRAME_EXTENSION = '.six'
local SOURCE_EXTENSION_PATTERN = '%.png$'
local EXTRACTED_FRAME_READER = 'png'
local FASTEST_COMPRESSION = '1'

---@class VideoSpanProps
---@field start_seconds number
---@field frame_rate number
---@field frame_count integer

---@class VideoFramesProps
---@field encode MotionEncodeProps
---@field span VideoSpanProps
---@field is_wanted fun(): boolean
---@field on_done fun(frames: string[]?, failure: string?)

---@class video_frames
local video_frames = {}

local encoder_queue = conversion_queue.new(
  math.max(
    1,
    math.min(MAX_ENCODERS, math.floor(vim.uv.available_parallelism() / 2))
  )
)

---@param props MotionEncodeProps
---@param span VideoSpanProps
---@param directory string
---@return string[]
local function build_extract_command(props, span, directory)
  ---@type string[]
  local command = {
    props.ffmpeg,
    '-v',
    'error',
    '-noaccurate_seek',
    '-ss',
    ('%.6f'):format(span.start_seconds),
  }
  vim.list_extend(command, ffmpeg_input.arguments(props.reader, props.path))
  vim.list_extend(command, {
    '-vf',
    ('fps=%.6f:start_time=0,scale=%d:%d'):format(
      span.frame_rate,
      props.width,
      props.height
    ),
    '-frames:v',
    tostring(span.frame_count),
    '-compression_level',
    FASTEST_COMPRESSION,
    vim.fs.joinpath(directory, SOURCE_FILES),
  })
  return command
end

---@param props MotionEncodeProps
---@param directory string
---@param sources string[]
---@return string[]
local function build_encode_command(props, directory, sources)
  ---@type string[]
  local command = { props.magick, 'mogrify' }
  vim.list_extend(command, magick_limits.ARGUMENTS)
  vim.list_extend(command, { '-background', props.background })
  vim.list_extend(command, frame_encoding.frame_options(props))
  vim.list_extend(command, { '-path', directory, '-format', FRAME_FORMAT })
  for _, source in ipairs(sources) do
    command[#command + 1] = EXTRACTED_FRAME_READER .. ':' .. source
  end
  return command
end

---@param sources string[]
---@return string[]?
local function read_frames(sources)
  ---@type string[]
  local frames = {}
  for _, source in ipairs(sources) do
    local encoded = source:gsub(SOURCE_EXTENSION_PATTERN, FRAME_EXTENSION)
    local frame = file_reader.read(encoded)
    if not frame then return nil end
    frames[#frames + 1] = frame
  end
  return frames
end

---@param props VideoFramesProps
---@param directory string
---@param sources string[]
---@param finish fun(frames: string[]?, failure: string?)
local function encode(props, directory, sources, finish)
  local remaining_count = math.ceil(#sources / BATCH_FRAMES)
  local is_finished = false

  ---@param frames string[]?
  ---@param failure string?
  local function finish_once(frames, failure)
    if is_finished then return end
    is_finished = true
    finish(frames, failure)
  end

  ---@param command string[]
  ---@param result vim.SystemCompleted
  local function on_encoded(command, result)
    if is_finished then return end
    if result.code ~= 0 then
      finish_once(nil, conversion_warning.describe(command, result))
      return
    end
    remaining_count = remaining_count - 1
    if remaining_count > 0 then return end
    local frames = read_frames(sources)
    finish_once(frames, not frames and MISSING_FRAMES_FAILURE or nil)
  end

  for first = 1, #sources, BATCH_FRAMES do
    local command = build_encode_command(
      props.encode,
      directory,
      vim.list_slice(sources, first, first + BATCH_FRAMES - 1)
    )
    encoder_queue.add {
      is_wanted = function() return not is_finished and props.is_wanted() end,
      run = function(on_done)
        conversion_process.run(command, function(result)
          on_done()
          on_encoded(command, result)
        end)
      end,
      on_dropped = finish_once,
    }
  end
end

---@param props VideoFramesProps
function video_frames.convert(props)
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, 'p')

  ---@param frames string[]?
  ---@param failure string?
  local function finish(frames, failure)
    vim.fn.delete(directory, 'rf')
    props.on_done(frames, failure)
  end

  local command = build_extract_command(props.encode, props.span, directory)
  conversion_process.run(command, function(result)
    if result.code ~= 0 then
      finish(nil, conversion_warning.describe(command, result))
      return
    end
    local sources = file_reader.list_sorted(directory, SOURCE_FILE_PATTERN)
    if #sources == 0 then
      finish({}, nil)
      return
    end
    encode(props, directory, sources, finish)
  end)
end

return video_frames
