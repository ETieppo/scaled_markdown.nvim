local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local LINK_FLAG = '1'
local TEXT_FLAG = '0'
local SPACE_PATTERN = '%s'

---@class LinkRunProps
---@field text string
---@field is_link boolean

---@class link_mask
local link_mask = {}

---@param piece string
---@param is_link boolean
---@return string
function link_mask.of(piece, is_link)
  return (is_link and LINK_FLAG or TEXT_FLAG):rep(#utf8_text.codepoints(piece))
end

---@param mask? string
---@return boolean
function link_mask.has_link(mask)
  return mask ~= nil and mask:find(LINK_FLAG, 1, true) ~= nil
end

---@param mask string
---@param position integer
---@return boolean
function link_mask.is_link(mask, position)
  return mask:sub(position, position) == LINK_FLAG
end

---@param text string
---@param mask string
---@return LinkRunProps[]
function link_mask.runs(text, mask)
  ---@type LinkRunProps[]
  local runs = {}
  for position, character in ipairs(utf8_text.split_characters(text)) do
    local is_link = link_mask.is_link(mask, position)
    local last_run = runs[#runs]
    if last_run and last_run.is_link == is_link then
      last_run.text = last_run.text .. character
    else
      runs[#runs + 1] = { text = character, is_link = is_link }
    end
  end
  return runs
end

---@param text string
---@param mask string
---@param lines string[]
---@return string[]
function link_mask.split_lines(text, mask, lines)
  local characters = utf8_text.split_characters(text)
  local position = 1
  ---@type string[]
  local line_masks = {}
  for line_index, line in ipairs(lines) do
    ---@type string[]
    local flags = {}
    for _, character in ipairs(utf8_text.split_characters(line)) do
      if character:match(SPACE_PATTERN) then
        flags[#flags + 1] = TEXT_FLAG
      else
        while
          characters[position] and characters[position]:match(SPACE_PATTERN)
        do
          position = position + 1
        end
        flags[#flags + 1] = link_mask.is_link(mask, position) and LINK_FLAG
          or TEXT_FLAG
        position = position + 1
      end
    end
    line_masks[line_index] = table.concat(flags)
  end
  return line_masks
end

return link_mask
