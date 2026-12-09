local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_pictures = require 'helpers.fake_pictures'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local MOD_NAME = 'table'
local MAX_WIDTH = 40
local NARROW_WIDTH = 30
local SHORT_HEIGHT = 6
local PICTURE_ROW = 2
---@type string[]
local LINES = {
  '| Name | Picture |',
  '| ---- | ------: |',
  '| text | ![a](a.png) |',
  '| b | c |',
  '',
}
---@type string[]
local WIDE_LINES = {
  '| Name | Picture |',
  '| ---- | ------- |',
  '| text | ![' .. ('x'):rep(60) .. '](a.png) |',
  '| b | c |',
  '',
}

---@param lines string[]
---@param reveal? RevealProps
---@return integer
local function render(lines, reveal)
  plugin_session.start_with_only(MOD_NAME, {}, {
    max_width = MAX_WIDTH,
    reveal = reveal,
  })
  local buf = buffer_factory.from_lines(lines)
  vim.api.nvim_win_set_cursor(0, { PICTURE_ROW + 1, 0 })
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@param row integer
---@return vim.api.keyset.set_extmark
local function overlay_details(buf, row)
  return extmark_reader.find(buf, extmark_predicates.overlay_on_row(row)).details
end

spec.describe('table pictures', function()
  ---@type ImageRequestProps[]
  local requests = {}

  spec.before_each(function() requests = fake_pictures.install() end)

  spec.it('draws a picture inside its cell', function()
    local buf = render(LINES)
    local placements = image_placement_registry.list(buf)
    expect.equal(#placements, 1, 'placements')
    expect.equal(placements[1].row, PICTURE_ROW, 'row')
    expect.equal(placements[1].row_offset, 0, 'on its line')
    expect.truthy(placements[1].is_window_anchored, 'stays with its table')
    local text =
      extmark_reader.virt_text_string(overlay_details(buf, PICTURE_ROW))
    local _, first_cell_end = text:find '│.-│'
    expect.equal(
      placements[1].col_offset,
      vim.fn.strdisplaywidth(text:sub(1, first_cell_end)) + 1,
      'inside the second cell'
    )
    expect.falsy(text:find('![', 1, true), 'source hidden')
  end)

  spec.it('makes the row as tall as the picture', function()
    local buf = render(LINES)
    local below = extmark_reader.find(
      buf,
      function(details, entry)
        return entry.row == PICTURE_ROW
          and extmark_predicates.virt_lines_below(details)
      end
    )
    expect.equal(
      #below.details.virt_lines,
      fake_pictures.ART.rows - 1,
      'extra rows'
    )
  end)

  spec.it('fits a picture into its share of the width', function()
    render(LINES)
    local borders, padding = 3, 4
    expect.equal(
      requests[1].max_columns,
      math.floor((MAX_WIDTH - borders - padding) / 2),
      'columns'
    )
  end)

  spec.it('fits the narrowest and shortest window showing it', function()
    local buf = render(LINES)
    local wide_win = vim.api.nvim_get_current_win()
    vim.cmd 'vsplit'
    vim.api.nvim_win_set_width(0, NARROW_WIDTH)
    local narrow_width = vim.api.nvim_win_get_width(0)
    vim.cmd 'split'
    vim.api.nvim_win_set_height(0, SHORT_HEIGHT)
    vim.api.nvim_set_current_win(wide_win)
    plugin_session.render(buf)
    vim.cmd 'only'
    local request = requests[#requests]
    local borders, padding, row_margin = 3, 4, 4
    expect.equal(
      request.max_columns,
      math.floor((narrow_width - borders - padding) / 2),
      'columns of the narrowest window'
    )
    expect.equal(
      request.max_rows,
      SHORT_HEIGHT - row_margin,
      'rows of the shortest window'
    )
  end)

  spec.it('keeps the picture on a revealed row', function()
    local buf = render(LINES, { cursor_line = true, visual_selection = false })
    expect.equal(#image_placement_registry.list(buf), 1, 'placements')
    expect.truthy(overlay_details(buf, PICTURE_ROW), 'source covered')
  end)

  spec.it('places the picture of a row that is drawn elsewhere', function()
    local buf = render(WIDE_LINES)
    local placement = image_placement_registry.list(buf)[1]
    expect.truthy(placement.row ~= PICTURE_ROW, 'anchored to another row')
    expect.truthy(placement.row_offset ~= 0, 'beside that row')
    expect.truthy(placement.hides_source, 'source concealed')
    expect.equal(placement.source.row, PICTURE_ROW, 'source row')
  end)

  spec.it('keeps the text of a picture that is converting', function()
    stub.replace(image_service, 'request', function() return nil end)
    stub.replace(image_service, 'last_drawn', function() return nil end)
    local buf = render(LINES)
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    local text =
      extmark_reader.virt_text_string(overlay_details(buf, PICTURE_ROW))
    expect.truthy(text:find('![a](a.png)', 1, true), 'text')
  end)

  spec.it('keeps the text when pictures are not available', function()
    stub.replace(image_service, 'is_available', function() return false end)
    local buf = render(LINES)
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.equal(#requests, 0, 'requests')
  end)

  spec.it('empties the cell of an image meant for the other theme', function()
    local background = vim.o.background
    vim.o.background = 'dark'
    local buf = render {
      '| Name | Picture |',
      '| ---- | ------- |',
      '| t | ![a](a.png#gh-light-mode-only) |',
      '',
    }
    vim.o.background = background
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    local text =
      extmark_reader.virt_text_string(overlay_details(buf, PICTURE_ROW))
    expect.falsy(text:find('![', 1, true), 'empty')
  end)
end)
