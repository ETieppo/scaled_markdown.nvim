local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local ffmpeg_input = require 'scaled_markdown.core.image.ffmpeg_input'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'

local LONG_VIDEO_FRAME_RATE = 4
local DURATION_PATTERN = 'Duration: (%d+):(%d+):([%d.]+)'
local SOURCE_FILES = 'src-%04d.png'
local SOURCE_FILE_PATTERN = '^src%-%d+%.png$'
local MAX_VIDEO_ENCODERS = 8
local VIDEO_BATCH_FRAMES = 6
local MISSING_FRAMES_FAILURE = 'converted frames are missing'
local VIDEO_FRAME_FORMAT = 'six'
local VIDEO_FRAME_EXTENSION = '.six'
local SOURCE_EXTENSION_PATTERN = '%.png$'
local EXTRACTED_FRAME_READER = 'png'
local FASTEST_COMPRESSION = '1'

---@class video_frames
local video_frames = {}

---@param props MotionEncodeProps
---@param directory string
---@param sources string[]
---@return string[]
local function build_video_command(props, directory, sources)
  ---@type string[]
  local command = { props.magick, 'mogrify' }
  vim.list_extend(command, magick_limits.ARGUMENTS)
  vim.list_extend(command, { '-background', props.background })
  vim.list_extend(command, frame_encoding.frame_options(props))
  vim.list_extend(command, {
    '-path',
    directory,
    '-format',
    VIDEO_FRAME_FORMAT,
  })
  for _, source in ipairs(sources) do
    command[#command + 1] = EXTRACTED_FRAME_READER .. ':' .. source
  end
  return command
end

---@return integer
local function encoder_count()
  local parallelism = math.floor(vim.uv.available_parallelism() / 2)
  return math.max(1, math.min(MAX_VIDEO_ENCODERS, parallelism))
end

---@param sources string[]
---@return string[][]
local function split_batches(sources)
  ---@type string[][]
  local batches = {}
  for first = 1, #sources, VIDEO_BATCH_FRAMES do
    batches[#batches + 1] =
      vim.list_slice(sources, first, first + VIDEO_BATCH_FRAMES - 1)
  end
  return batches
end

---@param props MotionEncodeProps
---@return string[]
local function build_measure_command(props)
  ---@type string[]
  local command = { props.ffmpeg, '-hide_banner' }
  return vim.list_extend(
    command,
    ffmpeg_input.arguments(props.reader, props.path)
  )
end

---@param output string
---@param video_frame_rate number
---@return number
local function resolve_frame_rate(output, video_frame_rate)
  local hours, minutes, seconds = output:match(DURATION_PATTERN)
  local duration = (tonumber(hours) or 0) * 3600
    + (tonumber(minutes) or 0) * 60
    + (tonumber(seconds) or 0)
  if duration == 0 then return video_frame_rate end
  local whole_video_frame_rate = frame_encoding.MAX_FRAMES / duration
  return math.min(
    video_frame_rate,
    math.max(LONG_VIDEO_FRAME_RATE, whole_video_frame_rate)
  )
end

---@param props MotionEncodeProps
---@param directory string
---@param frame_rate number
---@return string[]
local function build_extract_command(props, directory, frame_rate)
  ---@type string[]
  local command = { props.ffmpeg, '-v', 'error' }
  vim.list_extend(command, ffmpeg_input.arguments(props.reader, props.path))
  vim.list_extend(command, {
    '-vf',
    ('fps=%.3f,scale=%d:%d'):format(frame_rate, props.width, props.height),
    '-frames:v',
    tostring(frame_encoding.MAX_FRAMES),
    '-compression_level',
    FASTEST_COMPRESSION,
    vim.fs.joinpath(directory, SOURCE_FILES),
  })
  return command
end

---@param batch string[]
---@return string[]?
local function read_batch(batch)
  ---@type string[]
  local frames = {}
  for _, source in ipairs(batch) do
    local encoded = source:gsub(SOURCE_EXTENSION_PATTERN, VIDEO_FRAME_EXTENSION)
    local frame = file_reader.read(encoded)
    if not frame then return nil end
    frames[#frames + 1] = frame
    vim.fn.delete(source)
    vim.fn.delete(encoded)
  end
  return frames
end

---@param props MotionEncodeProps
---@param directory string
---@param sources string[]
---@param frame_rate number
---@param on_update MotionUpdateListener
local function encode_video_batches(
  props,
  directory,
  sources,
  frame_rate,
  on_update
)
  local batches = split_batches(sources)
  ---@type table<integer, string[]>
  local frames_by_batch = {}
  local next_batch = 1
  local delivered_batches = 0
  local delivered_bytes = 0
  local is_stopped = false
  local frame_delay_ms = math.floor(1000 / frame_rate)

  local function deliver()
    ---@type string[]
    local frames = {}
    local is_truncated = false
    while frames_by_batch[delivered_batches + 1] and not is_truncated do
      delivered_batches = delivered_batches + 1
      for _, frame in ipairs(frames_by_batch[delivered_batches]) do
        if delivered_bytes + #frame > frame_encoding.MAX_TOTAL_BYTES then
          is_truncated = true
          break
        end
        delivered_bytes = delivered_bytes + #frame
        frames[#frames + 1] = frame
      end
      frames_by_batch[delivered_batches] = nil
    end
    if #frames == 0 and not is_truncated then return end
    ---@type integer[]
    local delays = {}
    for index = 1, #frames do
      delays[index] = frame_delay_ms
    end
    local is_complete = is_truncated or delivered_batches == #batches
    local is_wanted = on_update(
      { frames = frames, delays_ms = delays, is_complete = is_complete },
      nil
    )
    is_stopped = is_complete or is_wanted == false
  end

  local function dispatch()
    if is_stopped or next_batch > #batches then return end
    local index = next_batch
    next_batch = next_batch + 1
    local command = build_video_command(props, directory, batches[index])
    conversion_process.run(command, function(result)
      if is_stopped then return end
      local frames = result.code == 0 and read_batch(batches[index])
      if not frames then
        is_stopped = true
        on_update(
          nil,
          result.code == 0 and MISSING_FRAMES_FAILURE
            or conversion_warning.describe(command, result)
        )
        return
      end
      frames_by_batch[index] = frames
      deliver()
      dispatch()
    end)
  end

  for _ = 1, encoder_count() do
    dispatch()
  end
end

---@param props MotionEncodeProps
---@param directory string
---@param frame_rate number
---@param on_update MotionUpdateListener
local function extract_frames(props, directory, frame_rate, on_update)
  local command = build_extract_command(props, directory, frame_rate)
  conversion_process.run(command, function(result)
    if result.code ~= 0 then
      on_update(nil, conversion_warning.describe(command, result))
      return
    end
    local sources = file_reader.list_sorted(directory, SOURCE_FILE_PATTERN)
    if #sources < 2 then
      on_update(nil, nil)
      return
    end
    encode_video_batches(props, directory, sources, frame_rate, on_update)
  end)
end

---@param props MotionEncodeProps
---@param directory string
---@param on_update MotionUpdateListener
function video_frames.encode(props, directory, on_update)
  conversion_process.run(build_measure_command(props), function(result)
    local frame_rate =
      resolve_frame_rate(result.stderr or '', props.video_frame_rate)
    extract_frames(props, directory, frame_rate, on_update)
  end)
end

return video_frames
