local frame_splitter = require 'scaled_markdown.core.image.frame_splitter'

local STOP_SIGNAL = 'sigterm'
local SPAWN_FAILURE_CODE = -1

---@class FfmpegStreamProps
---@field take fun(frame_count: integer): string[]
---@field available fun(): integer
---@field result fun(): vim.SystemCompleted?
---@field read_until fun(frame_count: integer)
---@field close fun()

---@class ffmpeg_stream
local ffmpeg_stream = {}

---@param handle uv.uv_handle_t?
local function close_handle(handle)
  if handle and not handle:is_closing() then handle:close() end
end

---@param command string[]
---@param end_marker string
---@param on_change fun()
---@return FfmpegStreamProps
function ffmpeg_stream.open(command, end_marker, on_change)
  local output = assert(vim.uv.new_pipe(false))
  local errors = assert(vim.uv.new_pipe(false))
  local splitter = frame_splitter.new(end_marker)
  ---@type string[]
  local frames = {}
  ---@type string[]
  local error_parts = {}
  ---@type integer?
  local exit_code = nil
  local open_pipe_count = 2
  local wanted_count = 0
  local is_reading = false
  local is_closed = false
  ---@type uv.uv_process_t?
  local process = nil

  ---@return boolean
  local function is_over() return exit_code ~= nil and open_pipe_count == 0 end

  local function report()
    if not is_closed then on_change() end
  end

  ---@param pipe uv.uv_pipe_t
  local function finish_pipe(pipe)
    close_handle(pipe)
    open_pipe_count = open_pipe_count - 1
    if is_over() then report() end
  end

  local function pause()
    is_reading = false
    if not output:is_closing() then output:read_stop() end
  end

  ---@param failure string?
  ---@param data string?
  local function on_output(failure, data)
    if is_closed then return end
    if failure or not data then
      finish_pipe(output)
      return
    end
    vim.list_extend(frames, splitter.push(data))
    if #frames < wanted_count then return end
    pause()
    report()
  end

  local arguments = vim.list_slice(command, 2)
  ---@type table<string, any>
  local options = {
    args = arguments,
    stdio = { nil, output, errors },
    hide = true,
  }
  process = vim.uv.spawn(command[1], options, function(code)
    close_handle(process)
    process = nil
    exit_code = code
    if is_over() then report() end
  end)
  if process then
    errors:read_start(function(failure, data)
      if is_closed then return end
      if failure or not data then
        finish_pipe(errors)
      else
        error_parts[#error_parts + 1] = data
      end
    end)
  else
    exit_code = SPAWN_FAILURE_CODE
    finish_pipe(errors)
    finish_pipe(output)
  end

  ---@type FfmpegStreamProps
  return {
    take = function(frame_count)
      local taken = vim.list_slice(frames, 1, frame_count)
      frames = vim.list_slice(frames, frame_count + 1)
      return taken
    end,

    available = function() return #frames end,

    result = function()
      if not is_over() then return nil end
      return {
        code = exit_code --[[@as integer]],
        signal = 0,
        stderr = table.concat(error_parts),
      }
    end,

    read_until = function(frame_count)
      wanted_count = frame_count
      if is_reading or output:is_closing() then return end
      is_reading = true
      output:read_start(on_output)
    end,

    close = function()
      is_closed = true
      close_handle(output)
      close_handle(errors)
      if process then process:kill(STOP_SIGNAL) end
    end,
  }
end

return ffmpeg_stream
