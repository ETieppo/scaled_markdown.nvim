---@meta

---@class ExtmarkWriterProps
---@field set_extmark? fun(row: integer, col: integer, extmark_options: vim.api.keyset.set_extmark): integer
---@field set_picture_extmark? fun(row: integer, col: integer, extmark_options: vim.api.keyset.set_extmark): integer
---@field is_revealed? fun(row: integer): boolean
---@field is_edited? fun(row: integer): boolean
