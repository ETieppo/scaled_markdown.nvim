local GENERATED_BLOCK_OUTCOME_ENUM =
  require 'scaled_markdown.core.enums.generated_block_outcome_enum'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_service = require 'scaled_markdown.core.image.image_service'
local picture_block = require 'scaled_markdown.core.image.picture_block'
local render_diagnostics =
  require 'scaled_markdown.core.render.render_diagnostics'

---@class GeneratedBlockProps
---@field first_row integer
---@field last_row integer
---@field anchor_first_row? integer
---@field anchor_last_row? integer
---@field prefix? string
---@field generator PictureGeneratorProps
---@field text string
---@field key_parts? string[]
---@field options? table<string, any>
---@field resolve_width? fun(source: ImageSourceProps): string?
---@field is_centered? boolean
---@field starts_fitted? boolean
---@field scale? fun(scale: number): GeneratedScaleProps

---@class GeneratedScaleProps
---@field key_parts string[]
---@field options table<string, any>

---@class generated_block
local generated_block = {}

---@param block GeneratedBlockProps
---@return PictureEnlargeFn?
local function build_enlarge(block)
  local scale_request = block.scale
  if not scale_request then return nil end
  return function(buf, scale)
    local scaled = scale_request(scale)
    return (
      generated_picture.request {
        buf = buf,
        generator = block.generator,
        text = block.text,
        key_parts = scaled.key_parts,
        options = scaled.options,
      }
    )
  end
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block GeneratedBlockProps
---@return GeneratedBlockOutcomeEnum
function generated_block.render(context_dto, block)
  if not image_service.is_available() then
    return GENERATED_BLOCK_OUTCOME_ENUM.UNAVAILABLE
  end
  if picture_block.is_edited(context_dto, block.first_row, block.last_row) then
    return GENERATED_BLOCK_OUTCOME_ENUM.EDITED
  end
  local source, failure_message = generated_picture.request {
    buf = context_dto.buf,
    generator = block.generator,
    text = block.text,
    key_parts = block.key_parts,
    options = block.options,
  }
  if source == false then
    render_diagnostics.add(
      context_dto.buf,
      block.first_row,
      0,
      failure_message --[[@as string]]
    )
    return GENERATED_BLOCK_OUTCOME_ENUM.FAILED
  end
  if not source then return GENERATED_BLOCK_OUTCOME_ENUM.PENDING end
  local is_drawn = picture_block.render(context_dto, {
    first_row = block.first_row,
    last_row = block.last_row,
    anchor_first_row = block.anchor_first_row,
    anchor_last_row = block.anchor_last_row,
    prefix = block.prefix,
    source = source,
    width = block.resolve_width and block.resolve_width(source) or nil,
    is_centered = block.is_centered,
    starts_fitted = block.starts_fitted,
    enlarge = build_enlarge(block),
    is_drawing = true,
  })
  return is_drawn and GENERATED_BLOCK_OUTCOME_ENUM.DRAWN
    or GENERATED_BLOCK_OUTCOME_ENUM.PENDING
end

return generated_block
