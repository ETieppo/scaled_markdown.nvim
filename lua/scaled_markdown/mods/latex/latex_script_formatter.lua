local LATEX_SCRIPT_CHARACTERS =
  require 'scaled_markdown.mods.latex.latex_script_characters'
local identity_entries =
  require 'scaled_markdown.core.collection.identity_entries'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local SUPERSCRIPT_CHARACTERS =
  identity_entries.add(LATEX_SCRIPT_CHARACTERS.SUPERSCRIPT)
local SUBSCRIPT_CHARACTERS =
  identity_entries.add(LATEX_SCRIPT_CHARACTERS.SUBSCRIPT)

---@class latex_script_formatter
local latex_script_formatter = {}

---@param text string
---@param script_characters table<string, string>
---@return string?
local function map_every_character(text, script_characters)
  if text == '' then return nil end
  ---@type string[]
  local mapped_characters = {}
  for _, character in ipairs(utf8_text.split_characters(text)) do
    local mapped_character = script_characters[character]
    if not mapped_character then return nil end
    mapped_characters[#mapped_characters + 1] = mapped_character
  end
  return table.concat(mapped_characters)
end

---@param text string
---@return string?
function latex_script_formatter.to_superscript(text)
  return map_every_character(text, SUPERSCRIPT_CHARACTERS)
end

---@param text string
---@return string?
function latex_script_formatter.to_subscript(text)
  return map_every_character(text, SUBSCRIPT_CHARACTERS)
end

return latex_script_formatter
