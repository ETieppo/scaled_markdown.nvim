local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

local FOREIGN_NAMESPACE = 'heading_foreign_lines_spec'
local FOREIGN_LINE = 'PICTURE'
local ART_LINES = { 'ART1', 'ART2', 'ART3' }
local SCREEN_ROW_COUNT = 5

---@param buf integer
local function add_foreign_line(buf)
  vim.api.nvim_buf_set_extmark(
    buf,
    vim.api.nvim_create_namespace(FOREIGN_NAMESPACE),
    0,
    0,
    { virt_lines = { { { FOREIGN_LINE } } } }
  )
end

---@return string[]
local function screen_rows()
  vim.cmd.redraw()
  ---@type string[]
  local rows = {}
  for row = 1, SCREEN_ROW_COUNT do
    ---@type string[]
    local cells = {}
    for col = 1, vim.o.columns do
      cells[col] = vim.fn.screenstring(row, col)
    end
    rows[row] = vim.trim(table.concat(cells))
  end
  return rows
end

spec.describe('heading next to the lines of another plugin', function()
  spec.it('stays whole when it is drawn after them', function()
    plugin_session.start_with_only('heading', { icon = '' })
    ---@type TextArtProps?
    local finished_art = nil
    stub.replace(
      text_art_service,
      'request',
      ---@return TextArtProps?
      function() return finished_art end
    )
    local buf = plugin_session.render_lines { '# Title', 'text' }
    add_foreign_line(buf)
    finished_art = { lines = ART_LINES, renderer = 'typeface' }
    plugin_session.render(buf)
    expect.deep_equal(
      screen_rows(),
      { 'ART1', 'ART2', 'ART3', FOREIGN_LINE, 'text' },
      'screen'
    )
  end)
end)
