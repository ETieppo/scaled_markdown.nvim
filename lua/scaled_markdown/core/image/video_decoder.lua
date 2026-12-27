local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local ffmpeg_stream = require 'scaled_markdown.core.image.ffmpeg_stream'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

local IDLE_TIMEOUT_MS = 10000
local SAME_PLACE_TOLERANCE = 1e-6

---@class DecodeRequestProps
---@field command string[]
---@field end_marker string
---@field span VideoSpanProps
---@field is_wanted fun(): boolean
---@field on_done fun(frames: string[]?, failure: string?)

---@class VideoDecoderProps
---@field read fun(request: DecodeRequestProps)

---@class DecodingProps
---@field stream FfmpegStreamProps
---@field command string[]
---@field next_seconds number
---@field frame_rate number

---@class video_decoder
local video_decoder = {}

---@param first number
---@param second number
---@return boolean
local function is_same(first, second)
  return math.abs(first - second) < SAME_PLACE_TOLERANCE
end

---@return VideoDecoderProps
function video_decoder.new()
  ---@type DecodeRequestProps[]
  local requests = {}
  ---@type DecodingProps?
  local decoding = nil
  ---@type uv.uv_timer_t?
  local timer = nil

  local function stop_timer()
    if not timer then return end
    timer:stop()
    timer:close()
    timer = nil
  end

  local function close()
    stop_timer()
    if decoding then decoding.stream.close() end
    decoding = nil
  end

  ---@param timeout_ms integer
  ---@param on_timeout fun()
  local function restart_timer(timeout_ms, on_timeout)
    stop_timer()
    timer = vim.defer_fn(function()
      timer = nil
      on_timeout()
    end, timeout_ms)
  end

  local serve

  ---@param frames string[]?
  ---@param failure string?
  local function answer(frames, failure)
    local request = table.remove(requests, 1) --[[@as DecodeRequestProps]]
    request.on_done(frames, failure)
  end

  ---@param command string[]
  ---@param result vim.SystemCompleted
  local function fail(command, result)
    close()
    answer(nil, conversion_warning.describe(command, result))
  end

  ---@param request DecodeRequestProps
  ---@return DecodingProps
  local function resolve_decoding(request)
    local span = request.span
    if
      decoding
      and is_same(decoding.next_seconds, span.start_seconds)
      and is_same(decoding.frame_rate, span.frame_rate)
    then
      return decoding
    end
    close()
    decoding = {
      stream = ffmpeg_stream.open(
        request.command,
        request.end_marker,
        vim.schedule_wrap(function() serve() end)
      ),
      command = request.command,
      next_seconds = span.start_seconds,
      frame_rate = span.frame_rate,
    }
    return decoding
  end

  ---@param request DecodeRequestProps
  ---@return boolean is_answered
  local function serve_first(request)
    if not request.is_wanted() then
      close()
      answer(nil, nil)
      return true
    end
    local current = resolve_decoding(request)
    local stream, span = current.stream, request.span
    local result = stream.result()
    if stream.available() < span.frame_count then
      if not result then
        stream.read_until(span.frame_count)
        restart_timer(magick_limits.TIMEOUT_MS, function()
          fail(
            current.command,
            { code = process_runner.TIMEOUT_EXIT_CODE, signal = 0 }
          )
          serve()
        end)
        return false
      end
      if result.code ~= 0 then
        fail(current.command, result)
        return true
      end
    end
    current.next_seconds = span.start_seconds
      + span.frame_count / span.frame_rate
    answer(stream.take(span.frame_count), nil)
    return true
  end

  serve = function()
    while requests[1] do
      if not serve_first(requests[1]) then return end
    end
    if decoding then restart_timer(IDLE_TIMEOUT_MS, close) end
  end

  ---@type VideoDecoderProps
  return {
    read = function(request)
      requests[#requests + 1] = request
      if #requests == 1 then vim.schedule(serve) end
    end,
  }
end

return video_decoder
