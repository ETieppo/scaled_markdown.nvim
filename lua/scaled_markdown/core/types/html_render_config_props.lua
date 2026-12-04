---@meta

---@class HtmlElementStyleProps: ColorProps
---@field enabled? boolean
---@field highlight? string
---@field padding? string
---@field icon? string

---@class HtmlRenderConfigProps: HtmlElementStyleProps
---@field elements? table<string, HtmlElementStyleProps>
---@field conceal_comments? boolean
---@field link_icon? string
---@field image_icon? string
