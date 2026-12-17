local magick_source = require 'scaled_markdown.core.image.magick_source'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local png_size = require 'scaled_markdown.core.image.png_size'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local rgba_pixel = require 'scaled_markdown.core.raster.rgba_pixel'

local FIRST_CODEPOINT = 0xF0000
local FIRST_GLYPH_INDEX = 0x100000
local STRUT_DEPTH = 1
local STRUT_HEIGHT = 3
local COLOR = '#ffffff'
local HEIGHT_TOLERANCE = 1
local READ_TIMEOUT_MS = 2000
local FULL_BYTE = 255
local SOURCE_PREFIX = 'png:'
---@type string[]
local COVERAGE_ARGUMENTS = { '-alpha', 'extract', '-depth', '8', 'gray:-' }
---@type string[]
local PIXEL_ARGUMENTS = { '-depth', '8', 'rgba:-' }
local COLOR_BYTES = 3
local ALPHA_PATTERN = '...(.)'
---@type GlyphOutlineProps
local EMPTY_OUTLINE = { commands = {} }

---@class GraphicsInlayProps
---@field width integer
---@field coverage string
---@field pixels? string
---@field baseline integer
---@field first_row integer
---@field last_row integer

---@class graphics_inlay
local graphics_inlay = {}

---@param index integer
---@return string
function graphics_inlay.character(index)
  return vim.fn.nr2char(FIRST_CODEPOINT + index, true)
end

---@param font_size integer
---@return InlinePictureOptionsProps
function graphics_inlay.picture_options(font_size)
  return {
    font_size = font_size,
    color = COLOR,
    strut_depth = STRUT_DEPTH,
    strut_height = STRUT_HEIGHT,
  }
end

---@param coverage string
---@param width integer
---@param height integer
---@return integer? first_row
---@return integer? last_row
local function find_ink_rows(coverage, width, height)
  ---@type integer?
  local first_row = nil
  ---@type integer?
  local last_row = nil
  for row = 0, height - 1 do
    if coverage:sub(row * width + 1, (row + 1) * width):find '%Z' then
      first_row = first_row or row
      last_row = row
    end
  end
  return first_row, last_row
end

---@param path string
---@param arguments string[]
---@param byte_count integer
---@return string?
local function read_bytes(path, arguments, byte_count)
  local command = magick_source.start_command()
  command[#command + 1] = SOURCE_PREFIX .. path
  local result = process_runner.run_sync(
    vim.list_extend(command, arguments),
    { text = false },
    READ_TIMEOUT_MS
  )
  local bytes = result.stdout or ''
  return result.code == 0 and #bytes == byte_count and bytes or nil
end

---@param path string
---@param pixel_count integer
---@param max_colors? integer
---@return string? coverage
---@return string? pixels
local function read_colored(path, pixel_count, max_colors)
  local arguments = vim.deepcopy(PIXEL_ARGUMENTS)
  if max_colors then
    arguments = vim.list_extend({ '-colors', tostring(max_colors) }, arguments)
  end
  local pixels = read_bytes(path, arguments, pixel_count * rgba_pixel.BYTES)
  if not pixels then return nil end
  return (pixels:gsub(ALPHA_PATTERN, '%1')), pixels
end

---@param path string
---@param font_size integer
---@param max_width number
---@param keeps_colors boolean
---@param max_colors? integer
---@return GraphicsInlayProps?
local function load(path, font_size, max_width, keeps_colors, max_colors)
  local width, height = png_size.read(path)
  if not width or not height or width > max_width then return nil end
  ---@type string?, string?
  local coverage, pixels
  if keeps_colors then
    coverage, pixels = read_colored(path, width * height, max_colors)
  elseif height <= font_size * STRUT_HEIGHT + HEIGHT_TOLERANCE then
    coverage = read_bytes(path, COVERAGE_ARGUMENTS, width * height)
  end
  if not coverage then return nil end
  local first_row, last_row = find_ink_rows(coverage, width, height)
  if not first_row or not last_row then return nil end
  return {
    width = width,
    coverage = coverage,
    pixels = pixels,
    baseline = height - font_size * STRUT_DEPTH,
    first_row = first_row,
    last_row = last_row,
  }
end

---@param paths string[]
---@param font_size integer
---@param max_width number
---@param keeps_colors? boolean[]
---@param max_colors? integer
---@return GraphicsInlayProps[]?
function graphics_inlay.load_all(
  paths,
  font_size,
  max_width,
  keeps_colors,
  max_colors
)
  local colors_per_picture = max_colors and math.floor(max_colors / #paths)
  ---@type GraphicsInlayProps[]
  local inlays = {}
  for index, path in ipairs(paths) do
    local inlay = load(
      path,
      font_size,
      max_width,
      keeps_colors ~= nil and keeps_colors[index],
      colors_per_picture
    )
    if not inlay then return nil end
    inlays[index] = inlay
  end
  return inlays
end

---@param face FontFaceProps
---@param inlays GraphicsInlayProps[]
---@param scale number
---@return FontFaceProps
function graphics_inlay.extend_face(face, inlays, scale)
  ---@param glyph_index integer
  ---@return GraphicsInlayProps?
  local function inlay_of(glyph_index)
    return inlays[glyph_index - FIRST_GLYPH_INDEX]
  end
  ---@type FontFaceProps
  local extended_face = vim.tbl_extend('force', face, {
    find_glyph_index = function(codepoint)
      local index = codepoint - FIRST_CODEPOINT
      if inlays[index] then return FIRST_GLYPH_INDEX + index end
      return face.find_glyph_index(codepoint)
    end,
    advance_width = function(glyph_index)
      local inlay = inlay_of(glyph_index)
      if inlay then return inlay.width / scale end
      return face.advance_width(glyph_index)
    end,
    kerning = function(left_glyph_index, right_glyph_index)
      if inlay_of(left_glyph_index) or inlay_of(right_glyph_index) then
        return 0
      end
      return face.kerning(left_glyph_index, right_glyph_index)
    end,
    load_outline = function(glyph_index)
      if inlay_of(glyph_index) then return EMPTY_OUTLINE end
      return face.load_outline(glyph_index)
    end,
  })
  return extended_face
end

---@param inlays GraphicsInlayProps[]
---@return integer ascent
---@return integer descent
function graphics_inlay.measure(inlays)
  local ascent, descent = 0, 0
  for _, inlay in ipairs(inlays) do
    ascent = math.max(ascent, inlay.baseline - inlay.first_row)
    descent = math.max(descent, inlay.last_row + 1 - inlay.baseline)
  end
  return ascent, descent
end

---@param bitmap CoverageBitmapProps
---@param inlay GraphicsInlayProps
---@param left integer
---@param baseline integer
---@param picture_colors? table<integer, string>
local function draw(bitmap, inlay, left, baseline, picture_colors)
  for row = inlay.first_row, inlay.last_row do
    local target_row = baseline - inlay.baseline + row
    if target_row >= 0 and target_row < bitmap.height then
      for column = 1, inlay.width do
        local target_column = left + column
        if target_column <= bitmap.width then
          local index = target_row * bitmap.width + target_column
          local pixel = row * inlay.width + column
          bitmap.values[index] = math.max(
            bitmap.values[index],
            inlay.coverage:byte(pixel) / FULL_BYTE
          )
          if inlay.pixels and picture_colors then
            local first_byte = (pixel - 1) * rgba_pixel.BYTES + 1
            picture_colors[index] =
              inlay.pixels:sub(first_byte, first_byte + COLOR_BYTES - 1)
          end
        end
      end
    end
  end
end

---@param bitmap CoverageBitmapProps
---@param inlays GraphicsInlayProps[]
---@param placements GlyphPlacementProps[]
---@param scale number
---@param baseline integer
---@param picture_colors? table<integer, string>
function graphics_inlay.draw_line(
  bitmap,
  inlays,
  placements,
  scale,
  baseline,
  picture_colors
)
  for _, placement in ipairs(placements) do
    local inlay = inlays[placement.glyph_index - FIRST_GLYPH_INDEX]
    if inlay then
      draw(
        bitmap,
        inlay,
        number_rounding.round(placement.x * scale),
        baseline,
        picture_colors
      )
    end
  end
end

return graphics_inlay
