---@class identity_entries
local identity_entries = {}

---@param mapping table<string, string>
---@return table<string, string>
function identity_entries.add(mapping)
  ---@type table<string, string>
  local extended_mapping = {}
  for _, value in pairs(mapping) do
    extended_mapping[value] = value
  end
  for key, value in pairs(mapping) do
    extended_mapping[key] = value
  end
  return extended_mapping
end

return identity_entries
