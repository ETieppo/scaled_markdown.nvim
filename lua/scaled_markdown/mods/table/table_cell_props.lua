---@meta

---@class TableCellSegmentProps
---@field text string
---@field is_code boolean
---@field highlight? string

---@class TableCellPictureProps
---@field image_id integer
---@field columns integer
---@field rows integer
---@field cells? ImageArtProps
---@field picture? PlacedPictureProps

---@class TableInlinePictureProps
---@field image_id integer
---@field col_offset integer

---@alias TablePictureLoaderProps fun(cell_text: string): picture: TableCellPictureProps?, is_hidden: boolean?

---@class TableCellHighlightsProps
---@field text string
---@field code string
