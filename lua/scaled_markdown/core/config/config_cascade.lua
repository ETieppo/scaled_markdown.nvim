local bit = require 'bit'

---@alias ConfigNodeProps table<string, any>
---@alias AxisSelectionProps table<integer, string>

---@class config_cascade
local config_cascade = {}

---@param axes ConfigAxisProps[]
---@param axis_index integer
---@return integer
local function axis_bit(axes, axis_index)
  return bit.lshift(1, #axes - axis_index)
end

---@param axis ConfigAxisProps
---@param node ConfigNodeProps
---@return ConfigNodeProps?
local function axis_parent(axis, node)
  if not axis.container then return node end
  local container = node[axis.container]
  return type(container) == 'table' and container or nil
end

---@param axis ConfigAxisProps
---@param key string
---@return boolean
local function is_axis_key(axis, key)
  if axis.keys and vim.tbl_contains(axis.keys, key) then return true end
  return axis.pattern ~= nil and key:match(axis.pattern) ~= nil
end

---@param axes ConfigAxisProps[]
---@param node ConfigNodeProps
---@return ConfigNodeProps
local function own_props(axes, node)
  ---@type ConfigNodeProps
  local props = {}
  for key, value in pairs(node) do
    local is_child = false
    for _, axis in ipairs(axes) do
      is_child = is_child
        or key == axis.container
        or (
          not axis.container
          and type(value) == 'table'
          and is_axis_key(axis, key)
        )
    end
    if not is_child then props[key] = vim.deepcopy(value) end
  end
  return props
end

---@param axes ConfigAxisProps[]
---@param node ConfigNodeProps
---@param first_axis_index integer
---@param keys_by_axis table<integer, table<string, boolean>>
local function collect_node_keys(axes, node, first_axis_index, keys_by_axis)
  for axis_index = first_axis_index, #axes do
    local axis = axes[axis_index]
    local parent = axis_parent(axis, node)
    for key, child in pairs(parent or {}) do
      if
        type(key) == 'string'
        and type(child) == 'table'
        and (axis.container or is_axis_key(axis, key))
      then
        keys_by_axis[axis_index][key] = true
        collect_node_keys(axes, child, axis_index + 1, keys_by_axis)
      end
    end
  end
end

---@param axes ConfigAxisProps[]
---@param sources ConfigNodeProps[]
---@return string[][]
local function collect_axis_keys(axes, sources)
  ---@type table<integer, table<string, boolean>>
  local keys_by_axis = {}
  for axis_index, axis in ipairs(axes) do
    keys_by_axis[axis_index] = {}
    for _, key in ipairs(axis.keys or {}) do
      keys_by_axis[axis_index][key] = true
    end
  end
  for _, source in ipairs(sources) do
    collect_node_keys(axes, source, 1, keys_by_axis)
  end
  ---@type string[][]
  local axis_keys = {}
  for axis_index = 1, #axes do
    axis_keys[axis_index] = vim.tbl_keys(keys_by_axis[axis_index])
    table.sort(axis_keys[axis_index])
  end
  return axis_keys
end

---@param axes ConfigAxisProps[]
---@param source ConfigNodeProps
---@param selection AxisSelectionProps
---@param mask integer
---@return ConfigNodeProps?
local function find_layer(axes, source, selection, mask)
  ---@type ConfigNodeProps?
  local node = source
  for axis_index = 1, #axes do
    if
      node
      and selection[axis_index]
      and bit.band(mask, axis_bit(axes, axis_index)) ~= 0
    then
      local parent = axis_parent(axes[axis_index], node)
      local child = parent and parent[selection[axis_index]]
      node = type(child) == 'table' and child or nil
    end
  end
  return node
end

---@param axes ConfigAxisProps[]
---@param selection AxisSelectionProps
---@return integer[]
local function build_layer_masks(axes, selection)
  ---@type integer[]
  local masks = {}
  local selected_mask = 0
  for axis_index = 1, #axes do
    if selection[axis_index] then
      selected_mask = bit.bor(selected_mask, axis_bit(axes, axis_index))
    end
  end
  for mask = 0, bit.lshift(1, #axes) - 1 do
    if bit.band(mask, selected_mask) == mask then masks[#masks + 1] = mask end
  end
  return masks
end

---@param axes ConfigAxisProps[]
---@param sources ConfigNodeProps[]
---@param selection AxisSelectionProps
---@return ConfigNodeProps
local function merge_layers(axes, sources, selection)
  ---@type ConfigNodeProps
  local merged = {}
  local masks = build_layer_masks(axes, selection)
  for _, source in ipairs(sources) do
    for _, mask in ipairs(masks) do
      local layer = find_layer(axes, source, selection, mask)
      if layer then
        merged = vim.tbl_deep_extend('force', merged, own_props(axes, layer))
      end
    end
  end
  return merged
end

---@param axes ConfigAxisProps[]
---@param sources ConfigNodeProps[]
---@param axis_keys string[][]
---@param selection AxisSelectionProps
---@param first_axis_index integer
---@return ConfigNodeProps
local function resolve_node(
  axes,
  sources,
  axis_keys,
  selection,
  first_axis_index
)
  local node = merge_layers(axes, sources, selection)
  for axis_index = first_axis_index, #axes do
    local axis = axes[axis_index]
    ---@type ConfigNodeProps
    local parent = node
    if axis.container then
      node[axis.container] = {}
      parent = node[axis.container]
    end
    for _, key in ipairs(axis_keys[axis_index]) do
      local child_selection = vim.deepcopy(selection)
      child_selection[axis_index] = key
      parent[key] =
        resolve_node(axes, sources, axis_keys, child_selection, axis_index + 1)
    end
  end
  return node
end

---@param sources ConfigNodeProps[]
---@param axes ConfigAxisProps[]
---@return ConfigNodeProps
function config_cascade.resolve(sources, axes)
  return resolve_node(axes, sources, collect_axis_keys(axes, sources), {}, 1)
end

return config_cascade
