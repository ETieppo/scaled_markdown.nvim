---@meta

---@class CodeBlockLanguageProps: GradientPaletteProps, MaxWidthProps
---@field enabled? boolean
---@field icon? string
---@field min_width? integer
---@field horizontal_padding? integer

---@class CodeBlockConfigProps: ModConfigProps, CodeBlockLanguageProps
---@field languages? table<string, CodeBlockLanguageProps>
---@field language_icons? table<string, string>
---@field default_language_icon? string
