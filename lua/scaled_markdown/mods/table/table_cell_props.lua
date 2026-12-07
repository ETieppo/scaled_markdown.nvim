---@meta

---@class TableCellSegmentProps
---@field text string
---@field is_code boolean

---@class TableCellPictureProps
---@field image_id integer
---@field columns integer
---@field rows integer
---@field picture? PlacedPictureProps

---@alias TablePictureLoaderProps fun(cell_text: string): picture: TableCellPictureProps?, is_hidden: boolean?

---@class TableCellProps
---@field text string
---@field segments TableCellSegmentProps[]
---@field picture? TableCellPictureProps
---@field start_col? integer
---@field end_col? integer
