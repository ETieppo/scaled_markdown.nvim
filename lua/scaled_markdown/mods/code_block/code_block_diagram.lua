local GENERATED_BLOCK_OUTCOME_ENUM =
  require 'scaled_markdown.core.enums.generated_block_outcome_enum'
local diagram_block = require 'scaled_markdown.core.diagram.diagram_block'

---@class code_block_diagram
local code_block_diagram = {}

---@param fenced_block_dto FencedBlockProps
---@param context_dto CodeBlockContextProps
---@return boolean
function code_block_diagram.render(fenced_block_dto, context_dto)
  return diagram_block.render(context_dto, fenced_block_dto)
    == GENERATED_BLOCK_OUTCOME_ENUM.DRAWN
end

return code_block_diagram
