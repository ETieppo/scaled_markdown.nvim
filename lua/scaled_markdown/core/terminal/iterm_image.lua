local SEQUENCE_FORMAT =
  '\27]1337;File=inline=1;size=%d;width=%dpx;height=%dpx;preserveAspectRatio=0;doNotMoveCursor=1:%s\7'
local SIZE_PATTERN =
  '^\27%]1337;File=inline=1;size=%d+;width=(%d+)px;height=(%d+)px;'

---@class iterm_image
local iterm_image = {}

---@param content string
---@param width integer
---@param height integer
---@return string
function iterm_image.build(content, width, height)
  return SEQUENCE_FORMAT:format(
    #content,
    width,
    height,
    vim.base64.encode(content)
  )
end

---@param payload string
---@return integer? width
---@return integer? height
function iterm_image.read_size(payload)
  local width, height = payload:match(SIZE_PATTERN)
  return tonumber(width), --[[@as integer?]]
    tonumber(height) --[[@as integer?]]
end

return iterm_image
