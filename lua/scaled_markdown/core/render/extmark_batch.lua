local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local cache_key = require 'scaled_markdown.core.cache.cache_key'

local NO_END = ''
local END_ROW_OPTION = 'end_row'
local END_COL_OPTION = 'end_col'

---@class ExtmarkBatchEntryProps
---@field row integer
---@field col integer
---@field options vim.api.keyset.set_extmark
---@field key string
---@field style string

---@class ExtmarkBatchProps
---@field add fun(row: integer, col: integer, options: vim.api.keyset.set_extmark)
---@field drop_inline_text fun(row: integer, start_col: integer, end_col: integer)
---@field list fun(): ExtmarkBatchEntryProps[]
---@field commit fun()

---@class PlacedExtmarkProps
---@field id integer
---@field key string

---@class extmark_batch
local extmark_batch = {}

---@type table<integer, table<integer, string>>
local style_by_id_by_buffer = {}
local unencodable_count = 0
local change_count = 0

---@param options vim.api.keyset.set_extmark
---@return string
local function encode_style(options)
  ---@type table<string, any>
  local style = {}
  for name, value in pairs(options) do
    if name ~= END_ROW_OPTION and name ~= END_COL_OPTION then
      style[name] = value
    end
  end
  local ok, encoded = pcall(vim.json.encode, style)
  if ok then return encoded end
  unencodable_count = unencodable_count + 1
  return tostring(unencodable_count)
end

---@param row integer
---@param col integer
---@param end_row integer?
---@param end_col integer?
---@param style string
---@return string
local function build_key(row, col, end_row, end_col, style)
  local has_end = end_row ~= nil or end_col ~= nil
  return cache_key.join {
    col,
    has_end and (end_row or row) or NO_END,
    has_end and (end_col or 0) or NO_END,
    style,
  }
end

---@param entries { key: string }[]
---@return string[]
local function collect_keys(entries)
  return vim.tbl_map(
    ---@param entry { key: string }
    ---@return string
    function(entry) return entry.key end,
    entries
  )
end

---@param entries ExtmarkBatchEntryProps[]
---@return table<integer, ExtmarkBatchEntryProps[]>
local function group_by_row(entries)
  ---@type table<integer, ExtmarkBatchEntryProps[]>
  local entries_by_row = {}
  for _, entry in ipairs(entries) do
    entries_by_row[entry.row] = entries_by_row[entry.row] or {}
    table.insert(entries_by_row[entry.row], entry)
  end
  return entries_by_row
end

---@param buf integer
---@param namespace_id integer
---@return table<integer, PlacedExtmarkProps[]>
local function collect_placed(buf, namespace_id)
  local style_by_id = style_by_id_by_buffer[buf] or {}
  ---@type table<integer, PlacedExtmarkProps[]>
  local placed_by_row = {}
  for _, extmark in
    ipairs(
      vim.api.nvim_buf_get_extmarks(
        buf,
        namespace_id,
        0,
        -1,
        { details = true }
      )
    )
  do
    local id, row, col, details =
      extmark[1], extmark[2], extmark[3], extmark[4] or {}
    placed_by_row[row] = placed_by_row[row] or {}
    table.insert(placed_by_row[row], {
      id = id,
      key = build_key(
        row,
        col,
        details.end_row,
        details.end_col,
        style_by_id[id] or ''
      ),
    })
  end
  for _, placed in pairs(placed_by_row) do
    table.sort(
      placed,
      ---@param first PlacedExtmarkProps
      ---@param second PlacedExtmarkProps
      function(first, second) return first.id < second.id end
    )
  end
  return placed_by_row
end

---@return integer
function extmark_batch.change_count() return change_count end

---@param buf integer
function extmark_batch.forget(buf) style_by_id_by_buffer[buf] = nil end

---@param buf integer
---@param namespace_id integer
---@return ExtmarkBatchProps
function extmark_batch.new(buf, namespace_id)
  ---@type ExtmarkBatchEntryProps[]
  local entries = {}
  ---@type ExtmarkBatchProps
  local batch = {
    add = function(row, col, options)
      local style = encode_style(options)
      entries[#entries + 1] = {
        row = row,
        col = col,
        options = options,
        key = build_key(row, col, options.end_row, options.end_col, style),
        style = style,
      }
    end,

    drop_inline_text = function(row, start_col, end_col)
      entries = vim.tbl_filter(
        ---@param entry ExtmarkBatchEntryProps
        ---@return boolean
        function(entry)
          return entry.row ~= row
            or entry.col < start_col
            or entry.col >= end_col
            or entry.options.virt_text_pos
              ~= VIRTUAL_TEXT_POSITION_ENUM.INLINE
        end,
        entries
      )
    end,

    list = function() return entries end,

    commit = function()
      local entries_by_row = group_by_row(entries)
      local old_style_by_id = style_by_id_by_buffer[buf] or {}
      ---@type table<integer, string>
      local style_by_id = {}
      ---@type table<integer, boolean>
      local is_kept_row = {}
      local has_changed = false
      for row, placed in pairs(collect_placed(buf, namespace_id)) do
        is_kept_row[row] = vim.deep_equal(
          collect_keys(placed),
          collect_keys(entries_by_row[row] or {})
        )
        for _, extmark in ipairs(placed) do
          if is_kept_row[row] then
            style_by_id[extmark.id] = old_style_by_id[extmark.id]
          else
            has_changed = true
            vim.api.nvim_buf_del_extmark(buf, namespace_id, extmark.id)
          end
        end
      end
      for _, entry in ipairs(entries) do
        if not is_kept_row[entry.row] then
          local ok, id = pcall(
            vim.api.nvim_buf_set_extmark,
            buf,
            namespace_id,
            entry.row,
            entry.col,
            entry.options
          )
          if ok then style_by_id[id] = entry.style end
          has_changed = true
        end
      end
      style_by_id_by_buffer[buf] = style_by_id
      if has_changed then change_count = change_count + 1 end
    end,
  }
  return batch
end

return extmark_batch
