local config_store = require 'scaled_markdown.core.config.config_store'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local png_size = require 'scaled_markdown.core.image.png_size'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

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
---@type GlyphOutlineProps
local EMPTY_OUTLINE = { commands = {} }

---@class GraphicsInlayProps
---@field width integer
---@field coverage string
---@field baseline integer
---@field first_row integer
---@field last_row integer

---@class graphics_inlay
local graphics_inlay = {}

---@return boolean
function graphics_inlay.is_available()
  local images = config_store.get().images --[[@as ImagesProps]]
  return images.enabled == true and vim.fn.executable(images.command) == 1
end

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
---@param font_size integer
---@param max_width number
---@return GraphicsInlayProps?
local function load(path, font_size, max_width)
  local width, height = png_size.read(path)
  if not width or not height or width > max_width then return nil end
  if height > font_size * STRUT_HEIGHT + HEIGHT_TOLERANCE then return nil end
  local command = magick_source.start_command()
  command[#command + 1] = SOURCE_PREFIX .. path
  vim.list_extend(command, COVERAGE_ARGUMENTS)
  local result =
    process_runner.run_sync(command, { text = false }, READ_TIMEOUT_MS)
  local coverage = result.stdout or ''
  if result.code ~= 0 or #coverage ~= width * height then return nil end
  local first_row, last_row = find_ink_rows(coverage, width, height)
  if not first_row or not last_row then return nil end
  return {
    width = width,
    coverage = coverage,
    baseline = height - font_size * STRUT_DEPTH,
    first_row = first_row,
    last_row = last_row,
  }
end

---@param paths string[]
---@param font_size integer
---@param max_width number
---@return GraphicsInlayProps[]?
function graphics_inlay.load_all(paths, font_size, max_width)
  ---@type GraphicsInlayProps[]
  local inlays = {}
  for index, path in ipairs(paths) do
    local inlay = load(path, font_size, max_width)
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
local function draw(bitmap, inlay, left, baseline)
  for row = inlay.first_row, inlay.last_row do
    local target_row = baseline - inlay.baseline + row
    if target_row >= 0 and target_row < bitmap.height then
      for column = 1, inlay.width do
        local target_column = left + column
        if target_column <= bitmap.width then
          local index = target_row * bitmap.width + target_column
          bitmap.values[index] = math.max(
            bitmap.values[index],
            inlay.coverage:byte(row * inlay.width + column) / FULL_BYTE
          )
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
function graphics_inlay.draw_line(bitmap, inlays, placements, scale, baseline)
  for _, placement in ipairs(placements) do
    local inlay = inlays[placement.glyph_index - FIRST_GLYPH_INDEX]
    if inlay then
      draw(bitmap, inlay, math.floor(placement.x * scale + 0.5), baseline)
    end
  end
end

return graphics_inlay
