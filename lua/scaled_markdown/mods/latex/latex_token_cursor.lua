local LATEX_TOKEN_KIND_ENUM =
  require 'scaled_markdown.mods.latex.latex_token_kind_enum'
local latex_tokenizer = require 'scaled_markdown.mods.latex.latex_tokenizer'

local OPTIONAL_OPEN = '['
local OPTIONAL_CLOSE = ']'
local STAR = '*'

---@class LatexArgumentSlotsProps
---@field count integer
---@field taken integer
---@field styles boolean[]

---@class LatexColorFrameProps
---@field is_display boolean
---@field is_environment boolean
---@field slots? LatexArgumentSlotsProps

---@class LatexTokenCursorProps
---@field tokens LatexTokenProps[]
---@field index integer
---@field output string[]
---@field frames LatexColorFrameProps[]

---@class latex_token_cursor
local latex_token_cursor = {}

---@param source string
---@param is_display boolean
---@return LatexTokenCursorProps
function latex_token_cursor.new(source, is_display)
  return {
    tokens = latex_tokenizer.tokenize(source),
    index = 1,
    output = {},
    frames = { { is_display = is_display, is_environment = false } },
  }
end

---@param cursor LatexTokenCursorProps
---@return LatexTokenProps?
function latex_token_cursor.peek(cursor) return cursor.tokens[cursor.index] end

---@param cursor LatexTokenCursorProps
---@return LatexColorFrameProps
function latex_token_cursor.frame(cursor) return cursor.frames[#cursor.frames] end

---@param cursor LatexTokenCursorProps
---@param text string
function latex_token_cursor.emit(cursor, text)
  cursor.output[#cursor.output + 1] = text
end

---@param cursor LatexTokenCursorProps
---@return string
function latex_token_cursor.copy_token(cursor)
  local token = cursor.tokens[cursor.index]
  cursor.index = cursor.index + 1
  local text = latex_tokenizer.to_source(token)
  latex_token_cursor.emit(cursor, text)
  return text
end

---@param cursor LatexTokenCursorProps
function latex_token_cursor.copy_whitespace(cursor)
  while
    cursor.tokens[cursor.index]
    and cursor.tokens[cursor.index].kind == LATEX_TOKEN_KIND_ENUM.WHITESPACE
  do
    latex_token_cursor.copy_token(cursor)
  end
end

---@param cursor LatexTokenCursorProps
---@return string
function latex_token_cursor.copy_group(cursor)
  local token = cursor.tokens[cursor.index]
  if not token then return '' end
  if token.kind ~= LATEX_TOKEN_KIND_ENUM.GROUP_OPEN then
    return latex_token_cursor.copy_token(cursor)
  end
  local first_inner_index = cursor.index + 1
  local depth = 0
  repeat
    local current = cursor.tokens[cursor.index]
    if current.kind == LATEX_TOKEN_KIND_ENUM.GROUP_OPEN then
      depth = depth + 1
    elseif current.kind == LATEX_TOKEN_KIND_ENUM.GROUP_CLOSE then
      depth = depth - 1
    end
    latex_token_cursor.copy_token(cursor)
  until depth == 0 or not cursor.tokens[cursor.index]
  local last_inner_index = depth == 0 and cursor.index - 2 or cursor.index - 1
  ---@type string[]
  local inner = {}
  for index = first_inner_index, last_inner_index do
    inner[#inner + 1] = latex_tokenizer.to_source(cursor.tokens[index])
  end
  return table.concat(inner)
end

---@param cursor LatexTokenCursorProps
---@param character string
---@return boolean
local function is_character(cursor, character)
  local token = cursor.tokens[cursor.index]
  return token ~= nil
    and token.kind == LATEX_TOKEN_KIND_ENUM.CHARACTER
    and token.value == character
end

---@param cursor LatexTokenCursorProps
function latex_token_cursor.copy_star(cursor)
  if is_character(cursor, STAR) then latex_token_cursor.copy_token(cursor) end
end

---@param cursor LatexTokenCursorProps
function latex_token_cursor.copy_optional(cursor)
  if not is_character(cursor, OPTIONAL_OPEN) then return end
  local depth = 0
  repeat
    local token = cursor.tokens[cursor.index]
    if token.kind == LATEX_TOKEN_KIND_ENUM.GROUP_OPEN then
      depth = depth + 1
    elseif token.kind == LATEX_TOKEN_KIND_ENUM.GROUP_CLOSE then
      depth = depth - 1
    end
    local is_closing = depth == 0 and is_character(cursor, OPTIONAL_CLOSE)
    latex_token_cursor.copy_token(cursor)
  until is_closing or not cursor.tokens[cursor.index]
end

---@param cursor LatexTokenCursorProps
---@return boolean is_argument
---@return boolean? style
function latex_token_cursor.take_argument(cursor)
  local slots = latex_token_cursor.frame(cursor).slots
  if not slots or slots.taken >= slots.count then return false, nil end
  slots.taken = slots.taken + 1
  return true, slots.styles[slots.taken]
end

---@param cursor LatexTokenCursorProps
---@param count integer
---@param styles? boolean[]
function latex_token_cursor.expect_arguments(cursor, count, styles)
  latex_token_cursor.frame(cursor).slots =
    { count = count, taken = 0, styles = styles or {} }
end

---@param cursor LatexTokenCursorProps
---@param is_display boolean
---@param is_environment boolean
function latex_token_cursor.push_frame(cursor, is_display, is_environment)
  cursor.frames[#cursor.frames + 1] =
    { is_display = is_display, is_environment = is_environment }
end

---@param cursor LatexTokenCursorProps
---@param is_environment boolean
function latex_token_cursor.pop_frame(cursor, is_environment)
  local frame = latex_token_cursor.frame(cursor)
  if #cursor.frames > 1 and frame.is_environment == is_environment then
    cursor.frames[#cursor.frames] = nil
  end
end

---@param cursor LatexTokenCursorProps
---@return LatexTokenProps?
function latex_token_cursor.next_significant(cursor)
  local index = cursor.index
  while
    cursor.tokens[index]
    and cursor.tokens[index].kind == LATEX_TOKEN_KIND_ENUM.WHITESPACE
  do
    index = index + 1
  end
  return cursor.tokens[index]
end

return latex_token_cursor
