local ffi = require 'ffi'
local frame_encoder = require 'scaled_markdown.core.image.frame_encoder'
local raw_frames = require 'scaled_markdown.core.image.raw_frames'

local FAILURE_EXIT_CODE = 1
local INCOMPLETE_FAILURE = 'a video frame is incomplete'

local arguments = _G.arg
local directory = arguments[1]
local width = tonumber(arguments[2]) --[[@as integer]]
local height = tonumber(arguments[3]) --[[@as integer]]
local first = tonumber(arguments[4]) --[[@as integer]]
local last = tonumber(arguments[5]) --[[@as integer]]
local frame_bytes = raw_frames.frame_bytes(width, height)
local encoder = frame_encoder.new(width, height)

---@generic T
---@param value T?
---@param failure string?
---@return T
local function require_success(value, failure)
  if value then return value end
  io.stderr:write(failure or '', '\n')
  os.exit(FAILURE_EXIT_CODE)
end

local function encode_frames()
  local source =
    require_success(io.open(raw_frames.source_path(directory), 'rb'))
  source:seek('set', (first - 1) * frame_bytes)
  for index = first, last do
    local content = source:read(frame_bytes)
    require_success(content and #content == frame_bytes, INCOMPLETE_FAILURE)
    local pixels = ffi.cast('const uint16_t *', content)
    local path = raw_frames.encoded_path(directory, index)
    local file = require_success(io.open(path, 'wb'))
    require_success(file:write(encoder.encode(pixels)))
    require_success(file:close())
  end
  source:close()
end

encode_frames()
