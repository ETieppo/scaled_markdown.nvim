local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'
local terminal_escape = require 'scaled_markdown.core.terminal.terminal_escape'
local tmux_passthrough =
  require 'scaled_markdown.core.terminal.tmux_passthrough'

local ESCAPE_START = '\27_G'
local CHUNK_SIZE = 4096
local MORE_CHUNKS_FLAG = 1
local LAST_CHUNK_FLAG = 0
local PLACEHOLDER_CONTROL_FORMAT =
  'a=T,U=1,f=32,s=%d,v=%d,t=d,q=2,i=%d,c=%d,r=%d'
local PNG_CONTROL_FORMAT = 'a=T,U=1,f=100,t=d,q=2,i=%d,c=%d,r=%d'
local OVERLAY_CONTROL_FORMAT = 'a=T,f=32,s=%d,v=%d,t=d,q=2,C=1,z=1'
local FIRST_CHUNK_FORMAT = '%s,m=%d;%s'
local NEXT_CHUNK_FORMAT = 'q=2,m=%d;%s'
local DELETE_IMAGE_FORMAT = 'a=d,d=I,q=2,i=%d'

---@class kitty_graphics_protocol
local kitty_graphics_protocol = {}

---@param control_payload string
---@return string
local function wrap(control_payload)
  return ESCAPE_START .. control_payload .. terminal_escape.STRING_TERMINATOR
end

---@param control_payloads string[]
local function send(control_payloads)
  local is_inside_tmux = tmux_client.is_inside()
  ---@type string[]
  local sequences = {}
  for index, control_payload in ipairs(control_payloads) do
    local sequence = wrap(control_payload)
    sequences[index] = is_inside_tmux and tmux_passthrough.wrap(sequence)
      or sequence
  end
  vim.api.nvim_ui_send(table.concat(sequences))
end

---@param encoded_data string
---@return string[]
local function split_chunks(encoded_data)
  ---@type string[]
  local chunks = {}
  for chunk_start = 1, math.max(1, #encoded_data), CHUNK_SIZE do
    chunks[#chunks + 1] =
      encoded_data:sub(chunk_start, chunk_start + CHUNK_SIZE - 1)
  end
  return chunks
end

---@param control string
---@param image_data string
---@param next_chunk_format? string
---@return string[]
local function build_chunk_payloads(control, image_data, next_chunk_format)
  local chunks = split_chunks(vim.base64.encode(image_data))
  ---@type string[]
  local control_payloads = {}
  for index, chunk in ipairs(chunks) do
    local chunk_flag = index < #chunks and MORE_CHUNKS_FLAG or LAST_CHUNK_FLAG
    control_payloads[index] = index == 1
        and FIRST_CHUNK_FORMAT:format(control, chunk_flag, chunk)
      or (next_chunk_format or NEXT_CHUNK_FORMAT):format(chunk_flag, chunk)
  end
  return control_payloads
end

---@param control string
---@param image_data string
---@param next_chunk_format? string
---@return string
function kitty_graphics_protocol.build_sequence(
  control,
  image_data,
  next_chunk_format
)
  return table.concat(
    vim.tbl_map(
      wrap,
      build_chunk_payloads(control, image_data, next_chunk_format)
    )
  )
end

---@param transmit KittyTransmitProps
---@return string[]
function kitty_graphics_protocol.build_transmit_payloads(transmit)
  return build_chunk_payloads(
    PLACEHOLDER_CONTROL_FORMAT:format(
      transmit.pixel_width,
      transmit.pixel_height,
      transmit.image_id,
      transmit.columns,
      transmit.rows
    ),
    transmit.rgba_pixels
  )
end

---@param rgba_pixels string
---@param pixel_width integer
---@param pixel_height integer
---@return string
function kitty_graphics_protocol.build_overlay(
  rgba_pixels,
  pixel_width,
  pixel_height
)
  return kitty_graphics_protocol.build_sequence(
    OVERLAY_CONTROL_FORMAT:format(pixel_width, pixel_height),
    rgba_pixels
  )
end

---@param transmit KittyTransmitProps
function kitty_graphics_protocol.transmit_pixels(transmit)
  send(kitty_graphics_protocol.build_transmit_payloads(transmit))
end

---@param picture KittyPngProps
function kitty_graphics_protocol.transmit_png(picture)
  send(
    build_chunk_payloads(
      PNG_CONTROL_FORMAT:format(picture.image_id, picture.columns, picture.rows),
      picture.png
    )
  )
end

---@param image_id integer
function kitty_graphics_protocol.delete_image(image_id)
  send { DELETE_IMAGE_FORMAT:format(image_id) }
end

return kitty_graphics_protocol
