local CORE_CONSTANTS = require 'scaled_markdown.core.constants'

local STOP_SIGNAL = 'sigterm'
local START_FORMAT = '--start=%.3f'
local DEMUXER_FORMAT = '--demuxer-lavf-format=%s'
local LINE_PATTERN = '([^\n]*)\n'
local LINE_END = '\n'
---@type string[]
local FIXED_ARGUMENTS = {
  '--no-config',
  '--load-scripts=no',
  '--ytdl=no',
  '--no-video',
  '--no-sub',
  '--no-terminal',
  '--force-window=no',
  '--input-media-keys=no',
  '--audio-file-auto=no',
  '--sub-auto=no',
  '--cover-art-auto=no',
  '--keep-open=yes',
  '--keep-open-pause=no',
  '--demuxer=lavf',
  '--demuxer-lavf-o=protocol_whitelist=file',
  '--input-ipc-client=fd://3',
}

---@class SoundSourceProps
---@field command string
---@field path string
---@field reader string

---@class MpvMessageProps
---@field event? string
---@field name? string
---@field data? any
---@field request_id? integer
---@field error? string

---@class MpvClientProps
---@field send fun(...: string|number|boolean)
---@field close fun()

---@class mpv_client
local mpv_client = {}

---@param source SoundSourceProps
---@param start_ms number
---@return string[]
local function build_arguments(source, start_ms)
  return vim.list_extend(vim.list_slice(FIXED_ARGUMENTS), {
    DEMUXER_FORMAT:format(source.reader),
    START_FORMAT:format(start_ms / CORE_CONSTANTS.MILLISECONDS_PER_SECOND),
    '--',
    source.path,
  })
end

---@param on_message fun(message: MpvMessageProps)
---@return fun(data: string)
local function line_reader(on_message)
  local pending = ''
  return function(data)
    pending = pending .. data
    local read_bytes = 0
    for line in pending:gmatch(LINE_PATTERN) do
      read_bytes = read_bytes + #line + #LINE_END
      local is_valid, message = pcall(vim.json.decode, line)
      if is_valid and type(message) == 'table' then on_message(message) end
    end
    pending = pending:sub(read_bytes + 1)
  end
end

---@param source SoundSourceProps
---@param start_ms number
---@param on_message fun(message: MpvMessageProps)
---@param on_exit fun()
---@return MpvClientProps?
function mpv_client.open(source, start_ms, on_message, on_exit)
  local pipe = vim.uv.new_pipe(false)
  if not pipe then return nil end
  ---@type uv.uv_process_t?
  local process = nil
  local is_closed = false

  local function close_pipe()
    if not pipe:is_closing() then pipe:close() end
  end

  ---@type table<string, any>
  local options = {
    args = build_arguments(source, start_ms),
    stdio = { nil, nil, nil, pipe },
    hide = true,
  }
  process = vim.uv.spawn(source.command, options, function()
    if process then process:close() end
    process = nil
    close_pipe()
    if not is_closed then on_exit() end
  end)
  if not process then
    close_pipe()
    return nil
  end

  local read = line_reader(function(message)
    if not is_closed then on_message(message) end
  end)
  pipe:read_start(function(failure, data)
    if failure or not data then
      close_pipe()
    else
      read(data)
    end
  end)

  ---@type MpvClientProps
  return {
    send = function(...)
      if pipe:is_closing() then return end
      pipe:write(vim.json.encode { command = { ... } } .. LINE_END)
    end,

    close = function()
      is_closed = true
      close_pipe()
      if process then process:kill(STOP_SIGNAL) end
    end,
  }
end

return mpv_client
