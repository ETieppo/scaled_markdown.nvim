local config_store = require 'scaled_markdown.core.config.config_store'

---@class fenced_block_renderer
local fenced_block_renderer = {}

---@param registered_mods RegisteredModProps[]
---@param build_mod_context fun(mod_config: ModConfigProps): RenderContextProps<ModConfigProps>
---@return fun(fenced_block_dto: FencedBlockProps): boolean
function fenced_block_renderer.new(registered_mods, build_mod_context)
  return function(fenced_block_dto)
    for _, registered_mod in ipairs(registered_mods) do
      local render = registered_mod.props.render_fenced_block
      local mod_config = config_store.get_mod_config(registered_mod.props.name)
      if render and mod_config.enabled then
        local ok, is_rendered =
          pcall(render, fenced_block_dto, build_mod_context(mod_config))
        if ok and is_rendered then return true end
      end
    end
    return false
  end
end

return fenced_block_renderer
