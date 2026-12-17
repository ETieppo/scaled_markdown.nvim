local IMAGE_READER_ENUM = require 'scaled_markdown.core.enums.image_reader_enum'
local config_store = require 'scaled_markdown.core.config.config_store'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local magick_limits = require 'scaled_markdown.core.image.magick_limits'

local VECTOR_DENSITY = '288'
---@type table<string, boolean>
local VECTOR_READERS =
  { [IMAGE_READER_ENUM.SVG] = true, [IMAGE_READER_ENUM.SVGZ] = true }
local FIRST_FRAME_SUFFIX = '[0]'
---@type string[]
local BLEND_ONLY_DRAWN_PIXELS = {
  '(',
  '+clone',
  '-flatten',
  '-alpha',
  'off',
  ')',
  '(',
  '-clone',
  '0',
  '-alpha',
  'extract',
  '-threshold',
  '5%',
  ')',
  '-delete',
  '0',
  '-compose',
  'CopyAlpha',
  '-composite',
}

---@class magick_source
local magick_source = { TRANSPARENT = 'none' }

---@param box ImageBoxProps
---@return string
function magick_source.resolve_geometry(box)
  local geometry = ('%dx%d'):format(box.width, box.height)
  if box.full_width then
    geometry = ('%dx'):format(box.full_width)
  elseif box.slice_top then
    geometry = ('%dx'):format(box.width)
  end
  return box.is_filled and geometry or geometry .. '>'
end

---@return boolean
function magick_source.is_available()
  local images = config_store.get().images --[[@as ImagesProps]]
  return images.enabled == true
    and executable_lookup.exists_cached(images.command)
end

---@return string[]
function magick_source.start_command()
  local images = config_store.get().images --[[@as ImagesProps]]
  return magick_limits.limited_command(images.command)
end

---@param source ImageSourceProps
---@param box ImageBoxProps
---@param background string
---@return string[]
function magick_source.read_at_shown_size(source, box, background)
  local command = magick_source.start_command()
  if box.is_sized then
    command[#command + 1] = source.reader .. ':' .. source.path
    return command
  end
  if box.is_filled and VECTOR_READERS[source.reader] then
    vim.list_extend(command, { '-density', VECTOR_DENSITY })
  end
  vim.list_extend(command, {
    '-background',
    background,
    source.reader .. ':' .. source.path .. FIRST_FRAME_SUFFIX,
    '-auto-orient',
  })
  if not box.is_transparent then command[#command + 1] = '-flatten' end
  vim.list_extend(command, { '-resize', magick_source.resolve_geometry(box) })
  if box.is_transparent then
    vim.list_extend(command, BLEND_ONLY_DRAWN_PIXELS)
  end
  return command
end

return magick_source
