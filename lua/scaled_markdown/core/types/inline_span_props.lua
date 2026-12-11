---@meta

---@class InlinePictureOptionsProps
---@field font_size integer
---@field color string
---@field strut_depth number
---@field strut_height number

---@class InlineSpanProps
---@field start_index integer
---@field end_index integer
---@field text string
---@field chunks [string, string][]
---@field request_picture fun(options?: InlinePictureOptionsProps): ImageSourceProps|false|nil
