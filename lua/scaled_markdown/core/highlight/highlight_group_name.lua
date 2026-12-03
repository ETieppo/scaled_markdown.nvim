local NAME_SEPARATOR = '_'
local NON_ALPHANUMERIC_PATTERN = '[^%w]'

---@class highlight_group_name
local highlight_group_name = {}

---@param base_name string
---@param colors string[]
---@return string
function highlight_group_name.for_colors(base_name, colors)
  ---@type string[]
  local color_names = {}
  for index, color in ipairs(colors) do
    color_names[index] = (color:gsub(NON_ALPHANUMERIC_PATTERN, ''))
  end
  return base_name
    .. NAME_SEPARATOR
    .. table.concat(color_names, NAME_SEPARATOR)
end

return highlight_group_name
