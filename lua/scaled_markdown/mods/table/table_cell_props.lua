---@meta

---@class TableCellSegmentProps
---@field text string
---@field is_code boolean
---@field highlight? string

---@class TableCellPictureProps
---@field image_id integer
---@field columns integer
---@field rows integer
---@field picture? PlacedPictureProps

---@class TableInlinePictureProps
---@field image_id integer
---@field col_offset integer

---@alias TablePictureLoaderProps fun(cell_text: string): picture: TableCellPictureProps?, is_hidden: boolean?

---@class TableCellProps
---@field text string
---@field segments TableCellSegmentProps[]
---@field picture? TableCellPictureProps
---@field inline_pictures? TableInlinePictureProps[]
---@field text_only? TableCellProps
---@field start_col? integer
---@field end_col? integer
