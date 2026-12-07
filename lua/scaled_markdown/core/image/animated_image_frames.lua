local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

local MAX_ANIMATION_PIXELS = 48 * 1000 * 1000
local DEFAULT_DELAY_MS = 100
local MIN_DECLARED_DELAY_CENTISECONDS = 2
local FRAME_FILES = 'frame-%04d.six'
local FRAME_FILE_PATTERN = '^frame%-%d+%.six$'
local DELAYS_FILE = 'delays.txt'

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

---@param directory string
---@return MotionFramesProps?
local function collect_animation(directory)
  ---@type string[]
  local frames = {}
  local total_bytes = 0
  for _, path in ipairs(file_reader.list_sorted(directory, FRAME_FILE_PATTERN)) do
    local frame = file_reader.read(path)
    if not frame then return nil end
    total_bytes = total_bytes + #frame
    if total_bytes > frame_encoding.MAX_TOTAL_BYTES then break end
    frames[#frames + 1] = frame
  end
  if #frames < 2 then return nil end
  return {
    frames = frames,
    delays_ms = read_delays(directory, #frames),
    is_complete = true,
  }
end

---@param props MotionEncodeProps
---@return string
local function animation_input(props)
  return ('%s:%s[0-%d]'):format(
    props.reader,
    props.path,
    frame_encoding.MAX_FRAMES - 1
  )
end

---@param props MotionEncodeProps
---@return string[]
local function build_measure_command(props)
  ---@type string[]
  local command = { props.magick, 'identify' }
  vim.list_extend(command, magick_limits.ARGUMENTS)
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
  ---@type string[]
  local command = { props.magick }
  vim.list_extend(command, magick_limits.ARGUMENTS)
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
    'sixel:' .. vim.fs.joinpath(directory, FRAME_FILES),
  })
  return command
end

---@param output string
---@return integer?
local function sum_pixels(output)
  local total = 0
  local found = false
  for width, height in output:gmatch '(%d+) (%d+)' do
    total = total + tonumber(width) * tonumber(height)
    found = true
  end
  return found and total or nil
end

---@param props MotionEncodeProps
---@param directory string
---@param on_update MotionUpdateListener
function animated_image_frames.encode(props, directory, on_update)
  local measure_command = build_measure_command(props)
  process_runner.run_async(
    measure_command,
    { text = true, timeout = magick_limits.TIMEOUT_MS },
    vim.schedule_wrap(
      ---@param measured vim.SystemCompleted
      function(measured)
        if measured.code ~= 0 then
          on_update(nil, conversion_warning.describe(measure_command, measured))
          return
        end
        local pixels = sum_pixels(measured.stdout or '')
        if not pixels or pixels > MAX_ANIMATION_PIXELS then
          on_update(nil, nil)
          return
        end
        local command = build_animation_command(props, directory)
        process_runner.run_async(
          command,
          { text = false, timeout = magick_limits.TIMEOUT_MS },
          vim.schedule_wrap(
            ---@param result vim.SystemCompleted
            function(result)
              if result.code ~= 0 then
                on_update(nil, conversion_warning.describe(command, result))
                return
              end
              on_update(collect_animation(directory), nil)
            end
          )
        )
      end
    )
  )
end

return animated_image_frames
