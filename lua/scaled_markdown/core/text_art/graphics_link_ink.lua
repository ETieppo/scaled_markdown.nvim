local coverage_rasterizer =
  require 'scaled_markdown.core.raster.coverage_rasterizer'
local glyph_run_rasterizer =
  require 'scaled_markdown.core.raster.glyph_run_rasterizer'
local link_mask = require 'scaled_markdown.core.text.link_mask'

local LINK_SHARE = 0.5

---@class GraphicsLinkInkProps
---@field coverage CoverageBitmapProps
---@field color string

---@class GraphicsLinkLayoutProps
---@field face FontFaceProps
---@field layouts TextLineLayoutProps[]
---@field scale number
---@field ascent integer
---@field line_height integer
---@field width integer
---@field height integer

---@class graphics_link_ink
local graphics_link_ink = {}

---@param style_props TextArtStyleProps
---@param shown_text string
---@param lines string[]
---@return string[]?
function graphics_link_ink.line_masks(style_props, shown_text, lines)
  local mask = shown_text == style_props.inlay_text
      and style_props.inlay_link_mask
    or style_props.link_mask
  if not style_props.link_color or not link_mask.has_link(mask) then
    return nil
  end
  return link_mask.split_lines(shown_text, mask --[[@as string]], lines)
end

---@param placements GlyphPlacementProps[]
---@param line_mask string
---@return GlyphPlacementProps[]
local function link_placements(placements, line_mask)
  ---@type GlyphPlacementProps[]
  local selected = {}
  for position, placement in ipairs(placements) do
    if link_mask.is_link(line_mask, position) then
      selected[#selected + 1] = placement
    end
  end
  return selected
end

---@param layout_dto GraphicsLinkLayoutProps
---@param line_masks string[]
---@return CoverageBitmapProps
function graphics_link_ink.draw(layout_dto, line_masks)
  local canvas =
    coverage_rasterizer.create_canvas(layout_dto.width, layout_dto.height)
  for line_index, layout in ipairs(layout_dto.layouts) do
    glyph_run_rasterizer.draw(
      canvas,
      layout_dto.face,
      link_placements(layout.placements, line_masks[line_index]),
      {
        scale_x = layout_dto.scale,
        scale_y = layout_dto.scale,
        origin_x = 0,
        origin_y = layout_dto.ascent
          + (line_index - 1) * layout_dto.line_height,
      }
    )
  end
  return coverage_rasterizer.to_bitmap(canvas)
end

---@param link_ink? GraphicsLinkInkProps
---@param index integer
---@param coverage number
---@return boolean
function graphics_link_ink.covers(link_ink, index, coverage)
  if not link_ink or coverage <= 0 then return false end
  return (link_ink.coverage.values[index] or 0) >= coverage * LINK_SHARE
end

return graphics_link_ink
