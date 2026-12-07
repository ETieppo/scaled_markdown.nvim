local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_batch = require 'scaled_markdown.core.render.extmark_batch'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'

---@type string[]
local LINES = { 'first line', 'second line', 'third line' }

---@param buf integer
---@param texts_by_row table<integer, string[]>
local function write(buf, texts_by_row)
  local batch = extmark_batch.new(buf, render_pipeline.namespace_id())
  for row, texts in pairs(texts_by_row) do
    for _, text in ipairs(texts) do
      batch.add(
        row,
        0,
        { virt_text = { { text, 'Normal' } }, virt_text_pos = 'inline' }
      )
    end
  end
  batch.commit()
end

---@param buf integer
---@return table<integer, integer[]>
local function ids_by_row(buf)
  ---@type table<integer, integer[]>
  local ids = {}
  for _, extmark in
    ipairs(
      vim.api.nvim_buf_get_extmarks(
        buf,
        render_pipeline.namespace_id(),
        0,
        -1,
        {}
      )
    )
  do
    ids[extmark[2]] = ids[extmark[2]] or {}
    table.insert(ids[extmark[2]], extmark[1])
  end
  return ids
end

spec.describe('extmark_batch', function()
  spec.before_each(
    function()
      plugin_session.start { renderer = 'plain', file_types = { 'none' } }
    end
  )

  spec.it('keeps the extmarks of rows that did not change', function()
    local buf = buffer_factory.from_lines(LINES)
    write(buf, { [0] = { 'a' }, [1] = { 'b' } })
    local before = ids_by_row(buf)
    write(buf, { [0] = { 'a' }, [1] = { 'c' } })
    local after = ids_by_row(buf)
    expect.deep_equal(after[0], before[0], 'same row kept')
    expect.not_equal(after[1][1], before[1][1], 'changed row replaced')
  end)

  spec.it('keeps the order of texts sharing a column', function()
    local buf = buffer_factory.from_lines(LINES)
    write(buf, { [0] = { 'a', 'c' } })
    write(buf, { [0] = { 'a', 'b', 'c' } })
    local extmarks = vim.api.nvim_buf_get_extmarks(
      buf,
      render_pipeline.namespace_id(),
      0,
      -1,
      { details = true }
    )
    table.sort(
      extmarks,
      ---@param first vim.api.keyset.get_extmark_item
      ---@param second vim.api.keyset.get_extmark_item
      ---@return boolean
      function(first, second) return first[1] < second[1] end
    )
    local texts = vim.tbl_map(
      ---@param extmark vim.api.keyset.get_extmark_item
      ---@return string
      function(extmark)
        return extmark_reader.virt_text_string(
          extmark[4] --[[@as vim.api.keyset.set_extmark]]
        )
      end,
      extmarks
    )
    expect.deep_equal(texts, { 'a', 'b', 'c' }, 'texts')
  end)

  spec.it('removes extmarks that are no longer written', function()
    local buf = buffer_factory.from_lines(LINES)
    write(buf, { [0] = { 'a' }, [1] = { 'b' } })
    write(buf, { [1] = { 'b' } })
    expect.equal(#extmark_reader.list(buf), 1, 'extmarks')
  end)

  spec.it('follows extmarks moved by an edit', function()
    local buf = buffer_factory.from_lines(LINES)
    write(buf, { [1] = { 'b' } })
    local before = ids_by_row(buf)
    vim.api.nvim_buf_set_lines(buf, 0, 0, false, { 'new' })
    write(buf, { [2] = { 'b' } })
    expect.deep_equal(ids_by_row(buf)[2], before[1], 'same extmark')
  end)

  spec.it('replaces a range whose end an edit moved', function()
    local buf = buffer_factory.from_lines(LINES)
    local function hide_first_word()
      local batch = extmark_batch.new(buf, render_pipeline.namespace_id())
      batch.add(0, 0, { end_row = 0, end_col = 5, conceal = '' })
      batch.commit()
    end
    hide_first_word()
    vim.api.nvim_buf_set_text(buf, 0, 2, 0, 2, { 'xx' })
    hide_first_word()
    local entries = extmark_reader.on_row(buf, 0)
    expect.equal(#entries, 1, 'one range')
    expect.equal(entries[1].details.end_col, 5, 'range end')
  end)
end)

spec.describe('render pipeline', function()
  spec.it('leaves rows the cursor did not touch alone', function()
    plugin_session.start { renderer = 'plain' }
    local buf = buffer_factory.from_lines { '**a**', '**b**', '**c**', '**d**' }
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    plugin_session.render(buf)
    local before = ids_by_row(buf)
    vim.api.nvim_win_set_cursor(0, { 4, 0 })
    plugin_session.render(buf)
    local after = ids_by_row(buf)
    expect.deep_equal(after[0], before[0], 'first row')
    expect.deep_equal(after[1], before[1], 'second row')
    expect.truthy(after[2], 'hidden again')
    expect.is_nil(after[3], 'revealed')
  end)
end)
