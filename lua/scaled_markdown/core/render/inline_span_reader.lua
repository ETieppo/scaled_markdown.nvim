local mod_text_reader = require 'scaled_markdown.core.render.mod_text_reader'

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

---@param mod_props ModProps
---@return (fun(text: string, context_dto: RenderContextDto<ModConfigProps>): InlineSpanProps[])?
local function find_hook(mod_props) return mod_props.read_inline_spans end

---@param registered_mods RegisteredModProps[]
---@param build_mod_context fun(mod_config: ModConfigProps): RenderContextDto<ModConfigProps>
---@return fun(text: string): InlineSpanProps[]
function inline_span_reader.new(registered_mods, build_mod_context)
  return function(text)
    ---@type InlineSpanProps[]
    local kept_spans = {}
    local spans = mod_text_reader.collect(
      registered_mods,
      build_mod_context,
      find_hook,
      text
    )
    for _, span in ipairs(spans) do
      if not overlaps_any(kept_spans, span) then
        kept_spans[#kept_spans + 1] = span
      end
    end
    table.sort(kept_spans, by_start)
    return kept_spans
  end
end

return inline_span_reader
