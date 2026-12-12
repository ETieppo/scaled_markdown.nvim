local config_store = require 'scaled_markdown.core.config.config_store'

---@class inline_span_reader
local inline_span_reader = {}

---@param kept_spans InlineSpanProps[]
---@param span InlineSpanProps
---@return boolean
local function overlaps_any(kept_spans, span)
  for _, kept_span in ipairs(kept_spans) do
    if
      span.start_index <= kept_span.end_index
      and kept_span.start_index <= span.end_index
    then
      return true
    end
  end
  return false
end

---@param first InlineSpanProps
---@param second InlineSpanProps
---@return boolean
local function by_start(first, second)
  return first.start_index < second.start_index
end

---@param registered_mods RegisteredModProps[]
---@param build_mod_context fun(mod_config: ModConfigProps): RenderContextProps<ModConfigProps>
---@return fun(text: string): InlineSpanProps[]
function inline_span_reader.new(registered_mods, build_mod_context)
  return function(text)
    ---@type InlineSpanProps[]
    local kept_spans = {}
    for _, registered_mod in ipairs(registered_mods) do
      local read = registered_mod.props.read_inline_spans
      local mod_config = config_store.get_mod_config(registered_mod.props.name)
      if read and mod_config.enabled then
        local ok, spans = pcall(read, text, build_mod_context(mod_config))
        for _, span in ipairs(ok and spans or {}) do
          if not overlaps_any(kept_spans, span) then
            kept_spans[#kept_spans + 1] = span
          end
        end
      end
    end
    table.sort(kept_spans, by_start)
    return kept_spans
  end
end

return inline_span_reader
