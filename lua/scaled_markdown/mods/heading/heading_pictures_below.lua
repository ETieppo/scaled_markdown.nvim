local heading_alignment =
  require 'scaled_markdown.mods.heading.heading_alignment'
local image_cells = require 'scaled_markdown.core.image.image_cells'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local node_width = require 'scaled_markdown.core.render.node_width'
local picture_request = require 'scaled_markdown.core.image.picture_request'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local FIRST_ROW_INDEX = 1

---@class heading_pictures_below
local heading_pictures_below = {}

---@param heading_dto HeadingDto
---@param context_dto HeadingContextDto
---@return integer
local function find_anchor_col(heading_dto, context_dto)
  if not vim.wo[context_dto.win].wrap then return heading_dto.start_col end
  return math.max(0, #context_dto.line_at(heading_dto.row) - 1)
end

---@param heading_dto HeadingDto
---@param pictures HeadingPictureProps[]
---@param heading_rows integer
---@param style_props HeadProps
---@param context_dto HeadingContextDto
function heading_pictures_below.render(
  heading_dto,
  pictures,
  heading_rows,
  style_props,
  context_dto
)
  if #pictures == 0 then return end
  local buf, row = context_dto.buf, heading_dto.row
  local writer = context_dto.writer.until_edited --[[@as ExtmarkWriterProps]]
  local area = shared_text_area.resolve(context_dto)
  local max_columns = math.max(
    1,
    node_width.resolve(area.width, style_props) - heading_dto.start_col
  )
  local max_rows = picture_request.max_rows(area, heading_rows)
  ---@type [string, string][][]
  local lines = {}
  for _, picture in ipairs(pictures) do
    local art, placed_picture, is_pending =
      picture_request.load(buf, picture.request, max_columns, max_rows)
    if art or is_pending then
      inlaid_picture_registry.add(buf, row, picture.start_col)
    end
    if art then
      local left = heading_dto.start_col
        + heading_alignment.center_offset(
          heading_dto,
          style_props,
          context_dto,
          art.columns
        )
      if not writer.is_revealed(row) then
        image_placement_registry.add(buf, {
          row = row,
          col = find_anchor_col(heading_dto, context_dto),
          col_offset = left,
          row_offset = heading_rows + #lines,
          image_id = art.positioned_image_id,
          source = {
            row = row,
            start_col = picture.start_col,
            end_col = picture.end_col,
          },
          picture = placed_picture,
        })
      end
      vim.list_extend(
        lines,
        image_cells.build_lines(
          art,
          FIRST_ROW_INDEX,
          virtual_text_chunks.BLANK_LINE,
          left
        )
      )
    end
  end
  if #lines == 0 then return end
  writer.set_extmark(row, #context_dto.line_at(row), { virt_lines = lines })
end

return heading_pictures_below
