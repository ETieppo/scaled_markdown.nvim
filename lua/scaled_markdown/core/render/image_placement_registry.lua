---@class image_placement_registry
local image_placement_registry = {}

---@type table<integer, ImagePlacementProps[]>
local placements_by_buffer = {}

---@param buf integer
function image_placement_registry.clear(buf) placements_by_buffer[buf] = nil end

---@param buf integer
---@param placement ImagePlacementProps
function image_placement_registry.add(buf, placement)
  local placements = placements_by_buffer[buf] or {}
  placements[#placements + 1] = placement
  placements_by_buffer[buf] = placements
end

---@param buf integer
---@return ImagePlacementProps[]
function image_placement_registry.list(buf)
  return placements_by_buffer[buf] or {}
end

---@param buf integer
---@param row integer
---@return ImagePlacementProps[]
function image_placement_registry.list_written_on(buf, row)
  return vim.tbl_filter(
    ---@param placement ImagePlacementProps
    ---@return boolean
    function(placement)
      local source_row = placement.source and placement.source.row
      return (source_row or placement.row) == row
    end,
    image_placement_registry.list(buf)
  )
end

return image_placement_registry
