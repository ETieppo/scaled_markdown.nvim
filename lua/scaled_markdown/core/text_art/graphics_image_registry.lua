local color_math = require 'scaled_markdown.core.highlight.color_math'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'

local IMAGE_HIGHLIGHT_PREFIX = 'ScaledMarkdownImage'
local IMAGE_ID_PROCESS_SPREAD = 0x3FF
local IMAGE_ID_BLOCK_SIZE = 0x4000

---@class graphics_image_registry
local graphics_image_registry = {}

local next_image_id = (vim.fn.getpid() % IMAGE_ID_PROCESS_SPREAD)
    * IMAGE_ID_BLOCK_SIZE
  + 1
---@type table<integer, boolean>
local transmitted_image_ids = {}
---@type table<integer, PositionedImageProps>
local positioned_images_by_id = {}

---@return integer
local function next_id()
  local image_id = next_image_id
  next_image_id = next_image_id + 1
  return image_id
end

---@param image_id integer
---@return string
local function build_highlight_group(image_id)
  return IMAGE_HIGHLIGHT_PREFIX .. image_id
end

---@param image_id integer
local function delete_transmitted(image_id)
  pcall(kitty_graphics_protocol.delete_image, image_id)
  vim.api.nvim_set_hl(0, build_highlight_group(image_id), {})
  transmitted_image_ids[image_id] = nil
end

---@return integer
---@return string
function graphics_image_registry.allocate()
  local image_id = next_id()
  local highlight_group = build_highlight_group(image_id)
  vim.api.nvim_set_hl(
    0,
    highlight_group,
    { fg = color_math.integer_to_hex(image_id) }
  )
  transmitted_image_ids[image_id] = true
  return image_id, highlight_group
end

---@param payload string
---@param columns integer
---@param rows integer
---@param strips? string[]
---@return integer
function graphics_image_registry.register_positioned(
  payload,
  columns,
  rows,
  strips
)
  local image_id = next_id()
  positioned_images_by_id[image_id] =
    { payload = payload, columns = columns, rows = rows, strips = strips }
  return image_id
end

---@param payload string
---@param columns integer
---@param rows integer
---@return integer
function graphics_image_registry.register_placeholder(payload, columns, rows)
  local image_id = next_id()
  positioned_images_by_id[image_id] = {
    payload = payload,
    columns = columns,
    rows = rows,
    shown_payload = payload,
  }
  return image_id
end

---@param image_id integer
---@return PositionedImageProps?
function graphics_image_registry.positioned(image_id)
  return positioned_images_by_id[image_id]
end

---@param art (TextArtProps|ImageArtProps|boolean)?
function graphics_image_registry.release(art)
  if type(art) ~= 'table' then return end
  if art.transmitted_image_id then
    delete_transmitted(art.transmitted_image_id)
  end
  if art.positioned_image_id then
    positioned_images_by_id[art.positioned_image_id] = nil
  end
end

function graphics_image_registry.release_all()
  for image_id in pairs(transmitted_image_ids) do
    delete_transmitted(image_id)
  end
  positioned_images_by_id = {}
end

return graphics_image_registry
