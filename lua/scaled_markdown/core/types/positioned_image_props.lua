---@meta

---@class PositionedImageProps
---@field payload string
---@field columns integer
---@field rows integer
---@field strips? string[] one payload per cell row, drawn when only part of the image is on screen

---@class PlacedPictureProps
---@field source ImageSourceProps

---@class PlacementSourceProps
---@field row integer
---@field start_col integer
---@field end_col integer

---@class ImagePlacementProps
---@field row integer
---@field col integer
---@field col_offset? integer display columns from the window's text start, in place of col
---@field image_id integer
---@field row_offset? integer screen rows below the line, for a picture drawn in its virtual lines
---@field hides_source? boolean the line's text is concealed, so it stays concealed under the cursor
---@field source? PlacementSourceProps where its source is, when that is not its line
---@field picture? PlacedPictureProps what to show full screen

---@class ScreenImagePlacementProps
---@field screen_row integer
---@field screen_col integer
---@field image_id integer
---@field strip? integer the cell row of the image drawn alone, when it is clipped
