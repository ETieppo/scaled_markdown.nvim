---@class text_edits
local text_edits = {}

---@param first TextEditProps
---@param second TextEditProps
---@return boolean
local function by_position(first, second)
  if first.start_index ~= second.start_index then
    return first.start_index < second.start_index
  end
  return first.end_index > second.end_index
end

---@param text string
---@param edits TextEditProps[]
---@param append fun(piece: string, start_index: integer)
function text_edits.apply(text, edits, append)
  table.sort(edits, by_position)
  local next_index = 1
  for _, edit in ipairs(edits) do
    if edit.start_index >= next_index then
      append(text:sub(next_index, edit.start_index - 1), next_index)
      append(edit.replacement, edit.start_index)
      next_index = edit.end_index + 1
    end
  end
  append(text:sub(next_index), next_index)
end

return text_edits
