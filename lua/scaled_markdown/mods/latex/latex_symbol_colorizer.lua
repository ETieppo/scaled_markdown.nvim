local LATEX_ARGUMENT_COMMANDS =
  require 'scaled_markdown.mods.latex.latex_argument_commands'
local LATEX_ATOM_KIND_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_atom_kind_enum'
local LATEX_SYMBOL_ATOMS =
  require 'scaled_markdown.mods.latex.latex_symbol_atoms'
local LATEX_TOKEN_KIND_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_token_kind_enum'
local latex_colored_atom =
  require 'scaled_markdown.mods.latex.latex_colored_atom'
local latex_token_cursor =
  require 'scaled_markdown.mods.latex.latex_token_cursor'
local latex_token_stream =
  require 'scaled_markdown.mods.latex.latex_token_stream'
local latex_tokenizer = require 'scaled_markdown.mods.latex.latex_tokenizer'

local DIGIT_PATTERN = '^%d$'
local PARAMETER_MARKER = '#'
local OPTIONAL_OPEN = '['
local BEGIN_COMMAND = 'begin'
local END_COMMAND = 'end'
local LINE_BREAK_COMMAND = '\\'
---@type boolean[]
local SCRIPT_ARGUMENT_STYLES = { false }

---@type table<string, boolean>
local LIMIT_COMMANDS = { limits = true, nolimits = true }

---@type table<LatexTokenKindEnum, boolean>
local SCRIPT_KINDS = {
  [LATEX_TOKEN_KIND_ENUM.SUPERSCRIPT] = true,
  [LATEX_TOKEN_KIND_ENUM.SUBSCRIPT] = true,
}

---@class LatexColorizerProps
---@field cursor LatexTokenCursorProps
---@field colors LatexPictureColorsProps
---@field is_colored boolean

---@class latex_symbol_colorizer
local latex_symbol_colorizer = {}

---@param cursor LatexTokenCursorProps
---@return boolean
local function is_script_next(cursor)
  local next_token = latex_token_cursor.next_significant(cursor)
  return next_token ~= nil and SCRIPT_KINDS[next_token.kind] == true
end

---@param colorizer LatexColorizerProps
---@param atom LatexAtomProps
---@return boolean?
local function resolve_limits(colorizer, atom)
  if atom.kind ~= LATEX_ATOM_KIND_ENUM.OPERATOR then return nil end
  local next_token = latex_token_cursor.next_significant(colorizer.cursor)
  if
    next_token
    and next_token.kind == LATEX_TOKEN_KIND_ENUM.COMMAND
    and LIMIT_COMMANDS[next_token.value]
  then
    return nil
  end
  return atom.has_limits == true
    and latex_token_cursor.frame(colorizer.cursor).is_display
end

---@param colorizer LatexColorizerProps
---@param source string
---@param atom LatexAtomProps?
---@param is_argument boolean
---@return string? closing_after_scripts
local function emit_atom(colorizer, source, atom, is_argument)
  local cursor = colorizer.cursor
  local color = atom and colorizer.colors.by_class[atom.symbol_class]
  local is_shrunk = atom ~= nil
    and atom.is_named_operator == true
    and not latex_token_cursor.frame(cursor).is_display
  if not atom or not color or is_shrunk then
    latex_token_cursor.emit(cursor, source)
    return nil
  end
  colorizer.is_colored = true
  local limits = resolve_limits(colorizer, atom)
  local opening, closing = latex_colored_atom.wrap {
    kind = atom.kind,
    color = color,
    is_argument = is_argument,
    limits = limits,
  }
  latex_token_cursor.emit(cursor, opening .. source)
  if limits ~= true and not is_argument and is_script_next(cursor) then
    return closing
  end
  latex_token_cursor.emit(cursor, closing)
  return nil
end

---@param cursor LatexTokenCursorProps
local function copy_environment_start(cursor)
  latex_token_cursor.copy_whitespace(cursor)
  local environment = latex_token_cursor.copy_group(cursor)
  latex_token_cursor.copy_optional(cursor)
  if LATEX_ARGUMENT_COMMANDS.ENVIRONMENTS_WITH_SPECIFICATION[environment] then
    latex_token_cursor.copy_group(cursor)
  end
  latex_token_cursor.push_frame(
    cursor,
    LATEX_ARGUMENT_COMMANDS.DISPLAY_ENVIRONMENTS[environment] == true,
    true
  )
end

---@param cursor LatexTokenCursorProps
---@param name string
local function copy_raw_arguments(cursor, name)
  latex_token_cursor.copy_star(cursor)
  latex_token_cursor.copy_optional(cursor)
  for _ = 1, LATEX_ARGUMENT_COMMANDS.RAW_GROUP_COUNTS[name] do
    latex_token_cursor.copy_whitespace(cursor)
    latex_token_cursor.copy_group(cursor)
    latex_token_cursor.copy_optional(cursor)
  end
end

---@param cursor LatexTokenCursorProps
---@param name string
---@param source string
---@return boolean
local function copy_structure_command(cursor, name, source)
  if LATEX_ARGUMENT_COMMANDS.RAW_NEXT_TOKEN[name] then
    latex_token_cursor.emit(cursor, source)
    latex_token_cursor.copy_whitespace(cursor)
    latex_token_cursor.copy_group(cursor)
  elseif LATEX_ARGUMENT_COMMANDS.STYLE_SWITCHES[name] ~= nil then
    latex_token_cursor.emit(cursor, source)
    latex_token_cursor.frame(cursor).is_display =
      LATEX_ARGUMENT_COMMANDS.STYLE_SWITCHES[name]
  elseif name == BEGIN_COMMAND then
    latex_token_cursor.emit(cursor, source)
    copy_environment_start(cursor)
  elseif name == END_COMMAND then
    latex_token_cursor.emit(cursor, source)
    copy_raw_arguments(cursor, name)
    latex_token_cursor.pop_frame(cursor, true)
  elseif LATEX_ARGUMENT_COMMANDS.RAW_GROUP_COUNTS[name] then
    latex_token_cursor.emit(cursor, source)
    copy_raw_arguments(cursor, name)
  else
    return false
  end
  return true
end

---@param cursor LatexTokenCursorProps
---@return boolean
local function is_optional_next(cursor)
  local next_token = latex_token_cursor.next_significant(cursor)
  return next_token ~= nil
    and next_token.kind == LATEX_TOKEN_KIND_ENUM.CHARACTER
    and next_token.value == OPTIONAL_OPEN
end

---@param colorizer LatexColorizerProps
---@return string? closing_after_scripts
local function color_command(colorizer)
  local cursor = colorizer.cursor
  local token = latex_token_cursor.peek(cursor) --[[@as LatexTokenProps]]
  local name = token.value
  local is_argument = latex_token_cursor.take_argument(cursor)
  latex_token_stream.advance(cursor)
  local source = latex_tokenizer.to_source(token)
  if copy_structure_command(cursor, name, source) then return nil end
  local closing_after_scripts = emit_atom(
    colorizer,
    source,
    LATEX_SYMBOL_ATOMS.BY_COMMAND[name],
    is_argument
  )
  local argument_count = LATEX_ARGUMENT_COMMANDS.ARGUMENT_COUNTS[name]
  if argument_count and is_optional_next(cursor) then
    latex_token_cursor.copy_whitespace(cursor)
  end
  if argument_count or name == LINE_BREAK_COMMAND then
    latex_token_cursor.copy_optional(cursor)
  end
  if argument_count then
    latex_token_cursor.expect_arguments(
      cursor,
      argument_count,
      LATEX_ARGUMENT_COMMANDS.ARGUMENT_STYLES[name]
    )
  end
  return closing_after_scripts
end

---@param token LatexTokenProps?
---@return boolean
local function is_digit(token)
  return token ~= nil
    and token.kind == LATEX_TOKEN_KIND_ENUM.CHARACTER
    and token.value:match(DIGIT_PATTERN) ~= nil
end

---@param colorizer LatexColorizerProps
---@return string? closing_after_scripts
local function color_character(colorizer)
  local cursor = colorizer.cursor
  local character = latex_token_cursor.peek(cursor).value
  local is_argument = latex_token_cursor.take_argument(cursor)
  latex_token_stream.advance(cursor)
  local text = character
  if character == PARAMETER_MARKER then
    latex_token_cursor.emit(cursor, character)
    if is_digit(latex_token_cursor.peek(cursor)) then
      latex_token_cursor.copy_token(cursor)
    end
    return nil
  end
  if character:match(DIGIT_PATTERN) and not is_argument then
    local next_token = latex_token_cursor.peek(cursor)
    while next_token and is_digit(next_token) do
      text = text .. next_token.value
      latex_token_stream.advance(cursor)
      next_token = latex_token_cursor.peek(cursor)
    end
  end
  return emit_atom(
    colorizer,
    text,
    LATEX_SYMBOL_ATOMS.BY_CHARACTER[character],
    is_argument
  )
end

---@param cursor LatexTokenCursorProps
local function open_group(cursor)
  local _, style = latex_token_cursor.take_argument(cursor)
  local is_display = latex_token_cursor.frame(cursor).is_display
  if style ~= nil then is_display = style end
  latex_token_cursor.copy_token(cursor)
  latex_token_cursor.push_frame(cursor, is_display, false)
end

---@param colorizer LatexColorizerProps
---@return string? closing_after_scripts
local function color_single_token(colorizer)
  local cursor = colorizer.cursor
  local kind = latex_token_cursor.peek(cursor).kind
  if kind == LATEX_TOKEN_KIND_ENUM.COMMAND then
    return color_command(colorizer)
  elseif kind == LATEX_TOKEN_KIND_ENUM.CHARACTER then
    return color_character(colorizer)
  elseif kind == LATEX_TOKEN_KIND_ENUM.GROUP_OPEN then
    open_group(cursor)
  elseif kind == LATEX_TOKEN_KIND_ENUM.GROUP_CLOSE then
    latex_token_cursor.copy_token(cursor)
    latex_token_cursor.pop_frame(cursor, false)
  elseif SCRIPT_KINDS[kind] then
    latex_token_cursor.copy_token(cursor)
    latex_token_cursor.expect_arguments(cursor, 1, SCRIPT_ARGUMENT_STYLES)
  else
    latex_token_cursor.copy_token(cursor)
  end
  return nil
end

---@param colorizer LatexColorizerProps
local function color_token(colorizer)
  local closing_after_scripts = color_single_token(colorizer)
  if not closing_after_scripts then return end
  local cursor = colorizer.cursor
  local script_opening, script_closing =
    latex_colored_atom.wrap_script(colorizer.colors.base)
  while is_script_next(cursor) do
    latex_token_cursor.copy_whitespace(cursor)
    latex_token_cursor.copy_token(cursor)
    latex_token_cursor.copy_whitespace(cursor)
    latex_token_cursor.emit(cursor, script_opening)
    latex_token_cursor.expect_arguments(cursor, 1, SCRIPT_ARGUMENT_STYLES)
    local frame_count = #cursor.frames
    if latex_token_cursor.peek(cursor) then color_token(colorizer) end
    while latex_token_cursor.peek(cursor) and #cursor.frames > frame_count do
      color_token(colorizer)
    end
    latex_token_cursor.emit(cursor, script_closing)
  end
  latex_token_cursor.emit(cursor, closing_after_scripts)
end

---@param formula string
---@param colors LatexPictureColorsProps
---@param is_display boolean
---@return string?
function latex_symbol_colorizer.colorize(formula, colors, is_display)
  ---@type LatexColorizerProps
  local colorizer = {
    cursor = latex_token_cursor.new(formula, is_display),
    colors = colors,
    is_colored = false,
  }
  while latex_token_cursor.peek(colorizer.cursor) do
    color_token(colorizer)
  end
  if not colorizer.is_colored then return nil end
  return table.concat(colorizer.cursor.output)
end

return latex_symbol_colorizer
