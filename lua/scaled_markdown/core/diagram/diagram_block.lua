local diagram_languages =
  require 'scaled_markdown.core.diagram.diagram_languages'
local generated_block = require 'scaled_markdown.core.image.generated_block'

---@class diagram_block
local diagram_block = {}

---@param context_dto RenderContextProps<MaxWidthProps>
---@param fenced_block_dto FencedBlockProps
---@return GeneratedBlockOutcomeEnum?
function diagram_block.render(context_dto, fenced_block_dto)
  local request = diagram_languages.request(fenced_block_dto.language)
  if not request then return nil end
  return generated_block.render(context_dto, {
    first_row = fenced_block_dto.first_row,
    last_row = fenced_block_dto.last_row,
    anchor_first_row = fenced_block_dto.first_content_row,
    anchor_last_row = fenced_block_dto.last_content_row,
    prefix = fenced_block_dto.prefix,
    generator = request.generator,
    text = fenced_block_dto.read_text(),
    key_parts = request.key_parts,
    options = request.options,
    resolve_width = request.resolve_width,
    starts_fitted = true,
  })
end

return diagram_block
