local INLINE_CODE_CAPTURE_ENUM =
  require 'scaled_markdown.mods.inline_code.inline_code_capture_enum'
local gradient_decoration =
  require 'scaled_markdown.core.highlight.gradient_decoration'
local inline_code_highlight =
  require 'scaled_markdown.mods.inline_code.highlight'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@alias InlineCodeContextProps RenderContextProps<InlineCodeConfigProps>

---@class inline_code_render
local inline_code_render = {}

---@param capture_dto CaptureProps
---@param context_dto InlineCodeContextProps
---@return InlineCodeCharacterProps[]
local function collect_characters(capture_dto, context_dto)
  ---@type InlineCodeCharacterProps[]
  local characters = {}
  for row = capture_dto.start_row, capture_dto.end_row do
    local line = context_dto.line_at(row)
    local start_col = row == capture_dto.start_row and capture_dto.start_col
      or 0
    local end_col = row == capture_dto.end_row and capture_dto.end_col or #line
    local col = start_col
    for _, character in
      ipairs(utf8_text.split_characters(line:sub(start_col + 1, end_col)))
    do
      characters[#characters + 1] = { row = row, col = col, text = character }
      col = col + #character
    end
  end
  return characters
end

---@param capture_dto CaptureProps
---@param context_dto InlineCodeContextProps
local function highlight_gradient(capture_dto, context_dto)
  local characters = collect_characters(capture_dto, context_dto)
  local total_width = 0
  for _, character in ipairs(characters) do
    total_width = total_width + utf8_text.display_width(character.text)
  end
  local column = 0
  for _, character in ipairs(characters) do
    context_dto.writer.set_extmark(character.row, character.col, {
      end_row = character.row,
      end_col = character.col + #character.text,
      hl_group = gradient_decoration.group_at(
        inline_code_highlight.GROUPS.CODE_SPAN,
        context_dto.mod_config,
        column,
        total_width
      ),
    })
    column = column + utf8_text.display_width(character.text)
  end
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function inline_code_render.render(capture_dto, mod_context_dto)
  ---@type InlineCodeContextProps
  local context_dto = mod_context_dto
  if capture_dto.name == INLINE_CODE_CAPTURE_ENUM.DELIMITER then
    context_dto.writer.set_extmark(
      capture_dto.start_row,
      capture_dto.start_col,
      {
        end_row = capture_dto.end_row,
        end_col = capture_dto.end_col,
        conceal = context_dto.mod_config.delimiter_replacement,
      }
    )
    return
  end
  if gradient_decoration.is_gradient(context_dto.mod_config) then
    highlight_gradient(capture_dto, context_dto)
    return
  end
  context_dto.writer.set_extmark(capture_dto.start_row, capture_dto.start_col, {
    end_row = capture_dto.end_row,
    end_col = capture_dto.end_col,
    hl_group = inline_code_highlight.GROUPS.CODE_SPAN,
  })
end

return inline_code_render
