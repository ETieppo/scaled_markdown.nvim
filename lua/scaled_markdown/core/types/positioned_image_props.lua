---@meta

---@class PositionedImageProps
---@field payload string
---@field columns integer
---@field rows integer
---@field strips? string[]

---@class PlacedPictureProps
---@field source ImageSourceProps
---@field motion? MotionProps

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
---@field hides_source? boolean
---@field source? PlacementSourceProps
---@field picture? PlacedPictureProps

---@class ScreenImagePlacementProps
---@field screen_row integer
---@field screen_col integer
---@field image_id integer
---@field strip? integer
