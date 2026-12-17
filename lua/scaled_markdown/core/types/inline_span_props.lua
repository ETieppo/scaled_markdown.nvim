---@meta

---@class InlinePictureOptionsProps
---@field font_size integer
---@field color string
---@field strut_depth number
---@field strut_height number
---@field css_font_size? number
---@field max_width? integer

---@class InlineSpanProps: TextIndexRangeProps
---@field text string
---@field chunks [string, string][]
---@field keeps_picture_colors? boolean
---@field picture? PictureRequestProps
---@field can_draw_picture? fun(options: InlinePictureOptionsProps): boolean
---@field request_picture? fun(options?: InlinePictureOptionsProps): ImageSourceProps|false|nil
