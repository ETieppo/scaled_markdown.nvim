local HTML_LATIN_ENTITIES =
  require 'scaled_markdown.core.html.html_latin_entities'
local HTML_PUNCTUATION_ENTITIES =
  require 'scaled_markdown.core.html.html_punctuation_entities'
local HTML_SYMBOL_ENTITIES =
  require 'scaled_markdown.core.html.html_symbol_entities'

local REFERENCE_PATTERN = '&(#?%w+);'
local DECIMAL_PATTERN = '^#(%d+)$'
local HEXADECIMAL_PATTERN = '^#[xX](%x+)$'
local DECIMAL_BASE = 10
local HEXADECIMAL_BASE = 16
local REPLACEMENT_CHARACTER = '\u{FFFD}'
local FIRST_PRINTABLE_CODEPOINT = 0x20
local FIRST_HIGH_CONTROL_CODEPOINT = 0x7F
local LAST_HIGH_CONTROL_CODEPOINT = 0x9F
local FIRST_SURROGATE_CODEPOINT = 0xD800
local LAST_SURROGATE_CODEPOINT = 0xDFFF
local LAST_CODEPOINT = 0x10FFFF
---@type table<string, string>
local CHARACTER_BY_NAME = vim.tbl_extend(
  'error',
  HTML_PUNCTUATION_ENTITIES,
  HTML_LATIN_ENTITIES,
  HTML_SYMBOL_ENTITIES
)

---@class html_entity_decoder
local html_entity_decoder = {}

---@param codepoint integer
---@return boolean
local function is_printable(codepoint)
  if codepoint < FIRST_PRINTABLE_CODEPOINT or codepoint > LAST_CODEPOINT then
    return false
  end
  local is_control = codepoint >= FIRST_HIGH_CONTROL_CODEPOINT
    and codepoint <= LAST_HIGH_CONTROL_CODEPOINT
  local is_surrogate = codepoint >= FIRST_SURROGATE_CODEPOINT
    and codepoint <= LAST_SURROGATE_CODEPOINT
  return not is_control and not is_surrogate
end

---@param reference string
---@return integer?
local function read_codepoint(reference)
  local decimal_digits = reference:match(DECIMAL_PATTERN)
  if decimal_digits then return tonumber(decimal_digits, DECIMAL_BASE) end
  local hexadecimal_digits = reference:match(HEXADECIMAL_PATTERN)
  return hexadecimal_digits and tonumber(hexadecimal_digits, HEXADECIMAL_BASE)
end

---@param reference string
---@return string?
local function decode_reference(reference)
  local codepoint = read_codepoint(reference)
  if not codepoint then return CHARACTER_BY_NAME[reference] end
  return is_printable(codepoint) and vim.fn.nr2char(codepoint, true)
    or REPLACEMENT_CHARACTER
end

---@param text string
---@return string
function html_entity_decoder.decode(text)
  return (text:gsub(REFERENCE_PATTERN, decode_reference))
end

return html_entity_decoder
