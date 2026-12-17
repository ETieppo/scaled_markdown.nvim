local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'

local PNG_CONTROL_FORMAT = 'a=f,i=%d,r=1,X=1,f=100,s=%d,v=%d,t=d,q=2'
local PNG_CONTROL_PATTERN = '^\27_Ga=f,i=(%d+),r=1,X=1,f=100,s=(%d+),v=(%d+),'
local OVERLAY_CONTROL_FORMAT = 'a=f,i=%d,r=1,f=32,s=%d,v=%d,x=%d,y=%d,t=d,q=2'
local NEXT_CHUNK_FORMAT = 'a=f,q=2,m=%d;%s'

---@class kitty_frame
local kitty_frame = {}

---@param image_id integer
---@param png string
---@param width integer
---@param height integer
---@return string
function kitty_frame.build(image_id, png, width, height)
  return kitty_graphics_protocol.build_sequence(
    PNG_CONTROL_FORMAT:format(image_id, width, height),
    png,
    NEXT_CHUNK_FORMAT
  )
end

---@param image_id integer
---@param rgba_pixels string
---@param rect FrameRectProps
---@return string
function kitty_frame.build_overlay(image_id, rgba_pixels, rect)
  return kitty_graphics_protocol.build_sequence(
    OVERLAY_CONTROL_FORMAT:format(
      image_id,
      rect.width,
      rect.height,
      rect.left,
      rect.top
    ),
    rgba_pixels,
    NEXT_CHUNK_FORMAT
  )
end

---@param payload string
---@return integer? image_id
---@return integer? width
---@return integer? height
function kitty_frame.read(payload)
  local image_id, width, height = payload:match(PNG_CONTROL_PATTERN)
  return tonumber(image_id), --[[@as integer?]]
    tonumber(width), --[[@as integer?]]
    tonumber(height) --[[@as integer?]]
end

return kitty_frame
