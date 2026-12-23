local mod_text_reader = require 'scaled_markdown.core.render.mod_text_reader'

---@class inline_style_reader
local inline_style_reader = {}

---@param mod_props ModProps
---@return (fun(text: string, context_dto: RenderContextDto<ModConfigProps>): InlineStyleProps[])?
local function find_hook(mod_props) return mod_props.read_inline_styles end

---@param registered_mods RegisteredModProps[]
---@param build_mod_context fun(mod_config: ModConfigProps): RenderContextDto<ModConfigProps>
---@return fun(text: string): InlineStyleProps[]
function inline_style_reader.new(registered_mods, build_mod_context)
  return function(text)
    return mod_text_reader.collect(
      registered_mods,
      build_mod_context,
      find_hook,
      text
    )
  end
end

return inline_style_reader
