---@meta

---@class ExtmarkWriterProps
---@field set_extmark? fun(row: integer, col: integer, extmark_options: vim.api.keyset.set_extmark): integer
---@field is_revealed? fun(row: integer): boolean
---@field drop_inline_text? fun(row: integer, start_col: integer, end_col: integer)
---@field until_edited? ExtmarkWriterProps
