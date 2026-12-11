---@meta

---@class PillCapsProps
---@field left string
---@field right string

---@class HeadProps: GradientPaletteProps, LegacyColorsProps, MaxWidthProps
---@field enabled? boolean
---@field icon? string
---@field icon_gap? string
---@field icon_position? IconPositionEnum
---@field style? HeadingLineStyleEnum
---@field link_color? boolean
---@field pill_caps? PillCapsProps
---@field pill_padding? string
---@field font? string
---@field symbols? string
---@field rows? integer
---@field line_height? number
---@field graphics? HeadProps
---@field typeface? HeadProps
---@field toilet? HeadProps
---@field figlet? HeadProps
---@field plain? HeadProps

---@class HeadingLevelProps
---@field h1? HeadProps
---@field h2? HeadProps
---@field h3? HeadProps
---@field h4? HeadProps
---@field h5? HeadProps
---@field h6? HeadProps

---@class LegacyHeadingStyleProps
---@field font? string
---@field symbols? string
---@field rows_by_level? integer[]
---@field line_height_cells_by_level? number[]
---@field fonts_by_level? string[]

---@class LegacyHeadingConfigProps
---@field icons_by_level? string[]
---@field line_styles_by_level? HeadingLineStyleEnum[]
---@field styles? table<RendererEnum, LegacyHeadingStyleProps>

---@class HeadingConfigProps: ModConfigProps, HeadProps, HeadingLevelProps, LegacyHeadingConfigProps
