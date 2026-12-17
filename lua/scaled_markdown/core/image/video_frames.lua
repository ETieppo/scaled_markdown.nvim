local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local ffmpeg_input = require 'scaled_markdown.core.image.ffmpeg_input'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local jpeg_frames = require 'scaled_markdown.core.image.jpeg_frames'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local png_frames = require 'scaled_markdown.core.image.png_frames'
local raw_frames = require 'scaled_markdown.core.image.raw_frames'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'

local MAX_ENCODERS = 8
local BATCH_FRAMES = 2
local MISSING_FRAMES_FAILURE = 'converted frames are missing'

---@class VideoSpanProps
---@field start_seconds number
---@field frame_rate number
---@field frame_count integer

---@class VideoFramesProps
---@field encode MotionEncodeProps
---@field span VideoSpanProps
---@field is_wanted fun(): boolean
---@field on_done fun(frames: string[]?, failure: string?)

---@class WholeFrameFormatProps
---@field SCALE_SUFFIX string
---@field FILES NumberedFilesProps
---@field output_arguments fun(directory: string): string[]
---@field build fun(content: string, props: MotionEncodeProps): string

---@class video_frames
local video_frames = {}

local encoder_queue = conversion_queue.new(
  math.max(
    1,
    math.min(MAX_ENCODERS, math.floor(vim.uv.available_parallelism() / 2))
  )
)

---@param props MotionEncodeProps
---@return WholeFrameFormatProps?
local function resolve_whole_format(props)
  if props.image_id then
    return png_frames --[[@as WholeFrameFormatProps]]
  end
  return props.is_jpeg and jpeg_frames --[[@as WholeFrameFormatProps]] or nil
end

---@param props MotionEncodeProps
---@param span VideoSpanProps
---@param directory string
---@return string[]
local function build_extract_command(props, span, directory)
  local format = resolve_whole_format(props) or raw_frames
  local command = ffmpeg_input.quiet_command(props.ffmpeg)
  vim.list_extend(command, {
    '-noaccurate_seek',
    '-ss',
    ('%.6f'):format(span.start_seconds),
  })
  vim.list_extend(command, ffmpeg_input.arguments(props.reader, props.path))
  vim.list_extend(command, {
    '-vf',
    ('fps=%.6f:start_time=0,scale=%d:%d%s'):format(
      span.frame_rate,
      props.width,
      props.height,
      format.SCALE_SUFFIX
    ),
    '-frames:v',
    tostring(span.frame_count),
  })
  vim.list_extend(command, format.output_arguments(directory))
  return command
end

---@param directory string
---@param frame_count integer
---@return string[]?
local function read_frames(directory, frame_count)
  ---@type string[]
  local frames = {}
  for index = 1, frame_count do
    local frame = file_reader.read(raw_frames.encoded_path(directory, index))
    if not frame then return nil end
    frames[index] = frame
  end
  return frames
end

---@param props VideoFramesProps
---@param directory string
---@param frame_count integer
---@param finish fun(frames: string[]?, failure: string?)
local function encode(props, directory, frame_count, finish)
  local remaining_count = math.ceil(frame_count / BATCH_FRAMES)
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
    local frames = read_frames(directory, frame_count)
    finish_once(frames, not frames and MISSING_FRAMES_FAILURE or nil)
  end

  for first = 1, frame_count, BATCH_FRAMES do
    local command = raw_frames.build_encode_command(
      directory,
      props.encode.width,
      props.encode.height,
      first,
      math.min(frame_count, first + BATCH_FRAMES - 1)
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
  local directory = temporary_directory.create()

  ---@param frames string[]?
  ---@param failure string?
  local function finish(frames, failure)
    temporary_directory.remove(directory)
    props.on_done(frames, failure)
  end

  local command = build_extract_command(props.encode, props.span, directory)
  conversion_process.run(command, function(result)
    if result.code ~= 0 then
      finish(nil, conversion_warning.describe(command, result))
      return
    end
    local whole_format = resolve_whole_format(props.encode)
    if whole_format then
      finish(
        vim.tbl_map(
          ---@param content string
          ---@return string
          function(content) return whole_format.build(content, props.encode) end,
          numbered_files.read_all(whole_format.FILES, directory)
        ),
        nil
      )
      return
    end
    local frame_count =
      raw_frames.count(directory, props.encode.width, props.encode.height)
    if frame_count == 0 then
      finish({}, nil)
      return
    end
    encode(props, directory, frame_count, finish)
  end)
end

return video_frames
