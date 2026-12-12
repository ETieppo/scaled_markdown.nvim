local INLINE_CODE_CAPTURE_ENUM =
  require 'scaled_markdown.mods.inline_code.inline_code_capture_enum'
local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local drawn_elsewhere = require 'scaled_markdown.core.parser.drawn_elsewhere'
local gradient_decoration =
  require 'scaled_markdown.core.highlight.gradient_decoration'
local inline_code_highlight =
  require 'scaled_markdown.mods.inline_code.highlight'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local OPENING_DELIMITER_PATTERN = '^`+'
local CLOSING_DELIMITER_PATTERN = '`+$'

---@alias InlineCodeContextProps RenderContextProps<InlineCodeConfigProps>

---@class inline_code_render
local inline_code_render = {}

---@param capture_dto CaptureProps
---@param context_dto InlineCodeContextProps
---@return TextRangeProps
local function resolve_content_range(capture_dto, context_dto)
  local first_line = context_dto.line_at(capture_dto.start_row)
  local last_line = context_dto.line_at(capture_dto.end_row)
  local opening_delimiter = first_line
    :sub(capture_dto.start_col + 1)
    :match(OPENING_DELIMITER_PATTERN) or ''
  local closing_delimiter = last_line
    :sub(1, capture_dto.end_col)
    :match(CLOSING_DELIMITER_PATTERN) or ''
  return {
    start_row = capture_dto.start_row,
    start_col = capture_dto.start_col + #opening_delimiter,
    end_row = capture_dto.end_row,
    end_col = capture_dto.end_col - #closing_delimiter,
  }
end

---@param content_range TextRangeProps
---@param context_dto InlineCodeContextProps
---@return InlineCodeCharacterProps[]
local function collect_characters(content_range, context_dto)
  ---@type InlineCodeCharacterProps[]
  local characters = {}
  for row = content_range.start_row, content_range.end_row do
    local line = context_dto.line_at(row)
    local start_col = row == content_range.start_row and content_range.start_col
      or 0
    local end_col = row == content_range.end_row and content_range.end_col
      or #line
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

---@param characters InlineCodeCharacterProps[]
---@return integer
local function measure_characters(characters)
  local width = 0
  for _, character in ipairs(characters) do
    width = width + utf8_text.display_width(character.text)
  end
  return width
end

---@param column integer
---@param total_width integer
---@param context_dto InlineCodeContextProps
---@return string
local function group_at(column, total_width, context_dto)
  return gradient_decoration.group_at(
    inline_code_highlight.GROUPS.CODE_SPAN,
    context_dto.mod_config,
    column,
    total_width
  )
end

---@param row integer
---@param col integer
---@param first_column integer
---@param total_width integer
---@param context_dto InlineCodeContextProps
local function add_padding(row, col, first_column, total_width, context_dto)
  ---@type [string, string][]
  local chunks = {}
  local column = first_column
  for _, character in
    ipairs(utf8_text.split_characters(context_dto.mod_config.padding))
  do
    virtual_text_chunks.append(
      chunks,
      character,
      group_at(column, total_width, context_dto)
    )
    column = column + utf8_text.display_width(character)
  end
  context_dto.writer.set_extmark(row, col, {
    virt_text = chunks,
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.INLINE,
  })
end

---@param characters InlineCodeCharacterProps[]
---@param first_column integer
---@param total_width integer
---@param context_dto InlineCodeContextProps
local function highlight_gradient(
  characters,
  first_column,
  total_width,
  context_dto
)
  local column = first_column
  for _, character in ipairs(characters) do
    context_dto.writer.set_extmark(character.row, character.col, {
      end_row = character.row,
      end_col = character.col + #character.text,
      hl_group = group_at(column, total_width, context_dto),
    })
    column = column + utf8_text.display_width(character.text)
  end
end

---@param capture_dto CaptureProps
---@param context_dto InlineCodeContextProps
local function render_code_span(capture_dto, context_dto)
  local content_range = resolve_content_range(capture_dto, context_dto)
  local characters = collect_characters(content_range, context_dto)
  local padding_width = utf8_text.display_width(context_dto.mod_config.padding)
  local content_width = measure_characters(characters)
  local total_width = content_width + padding_width * 2
  if gradient_decoration.is_gradient(context_dto.mod_config) then
    highlight_gradient(characters, padding_width, total_width, context_dto)
  else
    context_dto.writer.set_extmark(
      capture_dto.start_row,
      capture_dto.start_col,
      {
        end_row = capture_dto.end_row,
        end_col = capture_dto.end_col,
        hl_group = inline_code_highlight.GROUPS.CODE_SPAN,
      }
    )
  end
  if
    padding_width == 0
    or drawn_elsewhere.is_at(
      context_dto.buf,
      capture_dto.start_row,
      capture_dto.start_col
    )
  then
    return
  end
  add_padding(
    content_range.start_row,
    content_range.start_col,
    0,
    total_width,
    context_dto
  )
  add_padding(
    content_range.end_row,
    content_range.end_col,
    padding_width + content_width,
    total_width,
    context_dto
  )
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
  render_code_span(capture_dto, context_dto)
end

return inline_code_render
