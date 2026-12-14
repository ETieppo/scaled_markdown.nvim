local LATEX_ARROW_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_arrow_symbols'
local LATEX_ATOM_KIND_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_atom_kind_enum'
local LATEX_FUNCTION_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_function_symbols'
local LATEX_GREEK_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_greek_symbols'
local LATEX_LIMIT_OPERATORS =
  require 'scaled_markdown.mods.latex.latex_limit_operators'
local LATEX_MISC_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_misc_symbols'
local LATEX_OPERATOR_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_operator_symbols'
local LATEX_RELATION_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_relation_symbols'
local LATEX_SPACING_SYMBOLS =
  require 'scaled_markdown.mods.latex.latex_spacing_symbols'
local LATEX_SYMBOL_CLASS_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_symbol_class_enum'
local LATEX_SYMBOL_CLASSES =
  require 'scaled_markdown.mods.latex.latex_symbol_classes'

local DIGITS = '0123456789'

---@type table<string, LatexAtomKindEnum>
local KIND_BY_CHARACTER = {
  ['+'] = LATEX_ATOM_KIND_ENUM.BINARY,
  ['-'] = LATEX_ATOM_KIND_ENUM.BINARY,
  ['*'] = LATEX_ATOM_KIND_ENUM.BINARY,
  ['='] = LATEX_ATOM_KIND_ENUM.RELATION,
  ['<'] = LATEX_ATOM_KIND_ENUM.RELATION,
  ['>'] = LATEX_ATOM_KIND_ENUM.RELATION,
  ['('] = LATEX_ATOM_KIND_ENUM.OPENING,
  ['['] = LATEX_ATOM_KIND_ENUM.OPENING,
  [')'] = LATEX_ATOM_KIND_ENUM.CLOSING,
  [']'] = LATEX_ATOM_KIND_ENUM.CLOSING,
  ['|'] = LATEX_ATOM_KIND_ENUM.ORDINARY,
  ['/'] = LATEX_ATOM_KIND_ENUM.ORDINARY,
}

---@type table<string, LatexAtomKindEnum>
local KIND_BY_ESCAPED_CHARACTER = {
  ['{'] = LATEX_ATOM_KIND_ENUM.OPENING,
  ['}'] = LATEX_ATOM_KIND_ENUM.CLOSING,
  ['|'] = LATEX_ATOM_KIND_ENUM.ORDINARY,
}

---@type table<string, LatexAtomKindEnum>
local MISC_KIND_EXCEPTIONS = {
  langle = LATEX_ATOM_KIND_ENUM.OPENING,
  lceil = LATEX_ATOM_KIND_ENUM.OPENING,
  lfloor = LATEX_ATOM_KIND_ENUM.OPENING,
  lvert = LATEX_ATOM_KIND_ENUM.OPENING,
  lVert = LATEX_ATOM_KIND_ENUM.OPENING,
  rangle = LATEX_ATOM_KIND_ENUM.CLOSING,
  rceil = LATEX_ATOM_KIND_ENUM.CLOSING,
  rfloor = LATEX_ATOM_KIND_ENUM.CLOSING,
  rvert = LATEX_ATOM_KIND_ENUM.CLOSING,
  rVert = LATEX_ATOM_KIND_ENUM.CLOSING,
  land = LATEX_ATOM_KIND_ENUM.BINARY,
  lor = LATEX_ATOM_KIND_ENUM.BINARY,
}

---@type table<string, boolean>
local ORDINARY_OPERATOR_COMMANDS = { partial = true, nabla = true }

---@type table<string, boolean>
local UNCOLORED_COMMANDS = {
  mod = true,
  bmod = true,
  dots = true,
  ldots = true,
  cdots = true,
  vdots = true,
  ddots = true,
}

---@class LatexSymbolAtomsProps
---@field BY_COMMAND table<string, LatexAtomProps>
---@field BY_CHARACTER table<string, LatexAtomProps>

---@type LatexSymbolAtomsProps
local LATEX_SYMBOL_ATOMS = { BY_COMMAND = {}, BY_CHARACTER = {} }

---@param atoms table<string, LatexAtomProps>
---@param name string
---@param kind LatexAtomKindEnum
---@param symbol_class LatexSymbolClassEnum?
---@param has_limits? boolean
local function assign(atoms, name, kind, symbol_class, has_limits)
  if not symbol_class then return end
  atoms[name] =
    { kind = kind, symbol_class = symbol_class, has_limits = has_limits }
end

---@param symbols table<string, string>
---@param resolve_kind fun(name: string, symbol_class: LatexSymbolClassEnum?): LatexAtomKindEnum
local function assign_commands(symbols, resolve_kind)
  for name, symbol in pairs(symbols) do
    local symbol_class = LATEX_SYMBOL_CLASSES[symbol]
    local kind = resolve_kind(name, symbol_class)
    assign(
      LATEX_SYMBOL_ATOMS.BY_COMMAND,
      name,
      kind,
      not UNCOLORED_COMMANDS[name] and symbol_class or nil,
      kind == LATEX_ATOM_KIND_ENUM.OPERATOR and LATEX_LIMIT_OPERATORS[name]
        or nil
    )
  end
end

---@param kind LatexAtomKindEnum
---@return fun(): LatexAtomKindEnum
local function always(kind)
  return function() return kind end
end

assign_commands(LATEX_GREEK_SYMBOLS, always(LATEX_ATOM_KIND_ENUM.ORDINARY))
assign_commands(LATEX_RELATION_SYMBOLS, always(LATEX_ATOM_KIND_ENUM.RELATION))
assign_commands(LATEX_ARROW_SYMBOLS, always(LATEX_ATOM_KIND_ENUM.RELATION))
assign_commands(
  LATEX_MISC_SYMBOLS,
  function(name)
    return MISC_KIND_EXCEPTIONS[name] or LATEX_ATOM_KIND_ENUM.ORDINARY
  end
)
assign_commands(LATEX_OPERATOR_SYMBOLS, function(name, symbol_class)
  if ORDINARY_OPERATOR_COMMANDS[name] then
    return LATEX_ATOM_KIND_ENUM.ORDINARY
  end
  if symbol_class == LATEX_SYMBOL_CLASS_ENUM.LARGE_OPERATOR then
    return LATEX_ATOM_KIND_ENUM.OPERATOR
  end
  return LATEX_ATOM_KIND_ENUM.BINARY
end)
for name in pairs(LATEX_FUNCTION_SYMBOLS) do
  if not UNCOLORED_COMMANDS[name] then
    LATEX_SYMBOL_ATOMS.BY_COMMAND[name] = {
      kind = LATEX_ATOM_KIND_ENUM.OPERATOR,
      symbol_class = LATEX_SYMBOL_CLASS_ENUM.FUNCTION,
      has_limits = LATEX_LIMIT_OPERATORS[name],
      is_named_operator = true,
    }
  end
end
for name, kind in pairs(KIND_BY_ESCAPED_CHARACTER) do
  assign(
    LATEX_SYMBOL_ATOMS.BY_COMMAND,
    name,
    kind,
    LATEX_SYMBOL_CLASSES[LATEX_SPACING_SYMBOLS[name]]
  )
end
for character, kind in pairs(KIND_BY_CHARACTER) do
  assign(
    LATEX_SYMBOL_ATOMS.BY_CHARACTER,
    character,
    kind,
    LATEX_SYMBOL_CLASSES[character]
  )
end
for _, digit in ipairs(vim.split(DIGITS, '')) do
  assign(
    LATEX_SYMBOL_ATOMS.BY_CHARACTER,
    digit,
    LATEX_ATOM_KIND_ENUM.ORDINARY,
    LATEX_SYMBOL_CLASS_ENUM.NUMBER
  )
end

return LATEX_SYMBOL_ATOMS
