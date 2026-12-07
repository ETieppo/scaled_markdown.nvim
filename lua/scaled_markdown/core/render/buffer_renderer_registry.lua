---@class buffer_renderer_registry
local buffer_renderer_registry = {}

---@type table<integer, fun()>
local renderers_by_buffer = {}

---@param buf integer
---@param renderer fun()
function buffer_renderer_registry.set(buf, renderer)
  renderers_by_buffer[buf] = renderer
end

---@param buf integer
---@return (fun())?
function buffer_renderer_registry.get(buf) return renderers_by_buffer[buf] end

---@param buf integer
function buffer_renderer_registry.clear(buf) renderers_by_buffer[buf] = nil end

return buffer_renderer_registry
