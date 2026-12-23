---@meta

---@class CodeBlockDiagramProps
---@field enabled? boolean
---@field command? string
---@field puppeteer_config? string

---@class CodeBlockLanguageProps: ModConfigProps, GradientPaletteProps, MaxWidthProps
---@field diagram? CodeBlockDiagramProps
---@field icon? string
---@field min_width? integer
---@field horizontal_padding? integer
---@field keys? PanKeysProps

---@class CodeBlockConfigProps: ModConfigProps, CodeBlockLanguageProps
---@field languages? table<string, CodeBlockLanguageProps>
---@field language_icons? table<string, string>
---@field default_language_icon? string
