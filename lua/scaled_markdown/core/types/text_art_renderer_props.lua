---@meta

---@class TextArtRendererProps
---@field is_available fun(): boolean
---@field is_pending? fun(): boolean
---@field render_async fun(text: string, style_props: TextArtStyleProps, width: integer, on_done: fun(art: TextArtProps?))
