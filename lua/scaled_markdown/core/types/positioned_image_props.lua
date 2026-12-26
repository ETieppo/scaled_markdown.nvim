---@meta

---@class PositionedImageProps
---@field payload string
---@field columns integer
---@field rows integer
---@field strips? string[]
---@field shown_payload? string

---@alias PictureEnlargeFn fun(buf: integer, scale: number): ImageSourceProps|false|nil

---@class PlacedPictureProps
---@field source ImageSourceProps
---@field motion? MotionProps
---@field enlarge? PictureEnlargeFn
---@field is_drawing? boolean

---@class PlacementSourceProps
---@field row integer
---@field start_col integer
---@field end_col integer

---@class ImagePlacementProps
---@field row integer
---@field col integer
---@field col_offset? integer
---@field is_window_anchored? boolean
---@field image_id integer
---@field row_offset? integer
---@field is_inline? boolean
---@field hides_source? boolean
---@field hidden_from_row? integer
---@field hidden_until_row? integer
---@field source? PlacementSourceProps
---@field picture? PlacedPictureProps

---@class ScreenImagePlacementProps
---@field screen_row integer
---@field screen_col integer
---@field image_id integer
---@field strip? integer
---@field is_hidden? boolean
