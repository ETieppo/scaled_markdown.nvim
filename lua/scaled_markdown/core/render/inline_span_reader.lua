local config_store = require 'scaled_markdown.core.config.config_store'

---@class inline_span_reader
local inline_span_reader = {}

---@param registered_mods RegisteredModProps[]
---@param build_mod_context fun(mod_config: ModConfigProps): RenderContextProps<ModConfigProps>
---@return fun(text: string): InlineSpanProps[]
function inline_span_reader.new(registered_mods, build_mod_context)
  return function(text)
    for _, registered_mod in ipairs(registered_mods) do
      local read = registered_mod.props.read_inline_spans
      local mod_config = config_store.get_mod_config(registered_mod.props.name)
      if read and mod_config.enabled then
        local ok, spans = pcall(read, text, build_mod_context(mod_config))
        if ok and #spans > 0 then return spans end
      end
    end
    return {}
  end
end

return inline_span_reader
