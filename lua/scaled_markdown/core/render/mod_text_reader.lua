local config_store = require 'scaled_markdown.core.config.config_store'

---@alias FindModTextHookProps fun(mod_props: ModProps): function?

---@class mod_text_reader
local mod_text_reader = {}

---@generic T: TextIndexRangeProps
---@param registered_mods RegisteredModProps[]
---@param build_mod_context fun(mod_config: ModConfigProps): RenderContextDto<ModConfigProps>
---@param find_hook FindModTextHookProps
---@param text string
---@return T[]
function mod_text_reader.collect(
  registered_mods,
  build_mod_context,
  find_hook,
  text
)
  ---@type TextIndexRangeProps[]
  local items = {}
  for _, registered_mod in ipairs(registered_mods) do
    local read = find_hook(registered_mod.props)
    local mod_config = config_store.get_mod_config(registered_mod.props.name)
    if read and mod_config.enabled then
      local ok, mod_items = pcall(read, text, build_mod_context(mod_config))
      vim.list_extend(items, ok and mod_items or {})
    end
  end
  return items
end

return mod_text_reader
