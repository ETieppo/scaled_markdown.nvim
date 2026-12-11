local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local fake_pictures = require 'helpers.fake_pictures'
local image_service = require 'scaled_markdown.core.image.image_service'
local picture_layout = require 'scaled_markdown.core.image.picture_layout'
local picture_slices = require 'scaled_markdown.core.image.picture_slices'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type string[]
local LINES = {
  '> ```mermaid',
  '> graph LR',
  '>   A --> B',
  '>   B --> C',
  '> ```',
  'after',
}
local FIRST_ROW = 0
local LAST_ROW = 4
local START_COL = 2
local ANCHOR_ROW = 4
---@type integer[]
local ANCHOR_ROWS = { 0, 1, 2, 3, 4 }
---@type integer[]
local UNWRAPPED_ROWS = { 0, 1, 4 }
local OWN_COLUMNS = 50
local OWN_WIDTH = '500'
local ROOM_COLUMNS = 40
local MAX_ROWS = 12
local WIDE_COLUMNS = 100
local WIDE_WIDTH = '1000'
local LEFT_COLUMN = 8
---@type ImageSourceProps
local SOURCE = { path = '/cache/diagram.png', reader = 'png', version = '1' }
---@type PictureBlockPartProps[]
local PARTS = {
  { first_row = 0, last_row = 1, slice = { top_row = 0, rows = 6 } },
  { first_row = 2, last_row = 3, slice = { top_row = 6, rows = 6 } },
  { first_row = 4, last_row = 4, slice = { top_row = 12, rows = 4 } },
}

---@param overrides? table<string, any>
---@return PicturePlaceProps
local function build_place(overrides)
  local buf = buffer_factory.from_lines(LINES)
  local writer =
    extmark_writer.new(buf, render_pipeline.namespace_id(), {}, 0, nil, nil)
  local context_dto =
    render_context_builder.build(buf, vim.api.nvim_get_current_win(), writer)
  context_dto.mod_config = {}
  ---@type PicturePlaceProps
  local place = {
    context_dto = context_dto,
    block = {
      first_row = FIRST_ROW,
      last_row = LAST_ROW,
      source = SOURCE,
      width = OWN_WIDTH,
      is_drawing = true,
    },
    start_col = START_COL,
    anchor_row = ANCHOR_ROW,
    anchor_rows = ANCHOR_ROWS,
    unwrapped_rows = UNWRAPPED_ROWS,
    own_columns = OWN_COLUMNS,
    room_columns = ROOM_COLUMNS,
    max_rows = MAX_ROWS,
  }
  return vim.tbl_extend('force', place, overrides or {})
end

spec.describe('picture_layout', function()
  ---@type table<integer, PictureBlockPartProps[]>
  local parts_by_row_count
  ---@type CallArgumentsProps[]
  local slice_calls
  ---@type ImageRequestProps[]
  local prepared_requests

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    prepared_requests = select(2, fake_pictures.install())
    parts_by_row_count = {}
    stub.replace(
      picture_slices,
      'resolve',
      ---@param anchor_rows integer[]
      ---@return PictureBlockPartProps[]?
      function(_, _, _, anchor_rows) return parts_by_row_count[#anchor_rows] end
    )
    slice_calls = stub.spy(picture_slices, 'resolve')
  end)

  spec.describe('build', function()
    spec.it('does not pan a picture that fits its room', function()
      local place = build_place()
      expect.is_nil(picture_layout.build(place).pan, 'no size asked for')
      expect.is_nil(
        picture_layout.build(place, ROOM_COLUMNS - 1).pan,
        'narrower than its room'
      )
      expect.is_nil(
        picture_layout.build(place, ROOM_COLUMNS, LEFT_COLUMN).pan,
        'as wide as its room'
      )
    end)

    spec.it('pans a picture wider than its room over its width', function()
      local place = build_place()
      expect.deep_equal(
        picture_layout.build(place, WIDE_COLUMNS, LEFT_COLUMN).pan,
        { left_column = LEFT_COLUMN, full_columns = WIDE_COLUMNS },
        'from the column asked for'
      )
      expect.deep_equal(
        picture_layout.build(place, WIDE_COLUMNS).pan,
        { left_column = 0, full_columns = WIDE_COLUMNS },
        'from its left edge'
      )
    end)

    spec.it(
      'gives the block the width of a size that is not its own',
      function()
        local place = build_place()
        local block = picture_layout.build(place, WIDE_COLUMNS).block
        expect.equal(block.width, WIDE_WIDTH, 'width')
        expect.equal(block.source, SOURCE, 'source')
        expect.equal(block.last_row, LAST_ROW, 'last row')
        expect.truthy(block.is_drawing, 'drawing')
        expect.equal(place.block.width, OWN_WIDTH, 'width of the block it got')
      end
    )

    spec.it('leaves the block alone at its own size', function()
      local place = build_place()
      expect.equal(
        picture_layout.build(place, OWN_COLUMNS).block,
        place.block,
        'own size'
      )
      expect.equal(
        picture_layout.build(place).block,
        place.block,
        'no size asked for'
      )
    end)

    spec.it('cuts the picture along the rows that do not wrap', function()
      parts_by_row_count[#UNWRAPPED_ROWS] = PARTS
      local place = build_place()
      local layout = picture_layout.build(place, WIDE_COLUMNS, LEFT_COLUMN)
      expect.equal(layout.parts, PARTS, 'parts')
      expect.equal(#slice_calls, 1, 'asked once')
      local context_dto, block, start_col, rows, pan = unpack(slice_calls[1])
      expect.equal(context_dto, place.context_dto, 'context')
      expect.equal(block, layout.block, 'block at the size asked for')
      expect.equal(start_col, START_COL, 'start column')
      expect.deep_equal(rows, UNWRAPPED_ROWS, 'rows')
      expect.deep_equal(
        pan,
        { left_column = LEFT_COLUMN, full_columns = WIDE_COLUMNS },
        'pan'
      )
    end)

    spec.it('cuts along every row when the others hold no slices', function()
      parts_by_row_count[#ANCHOR_ROWS] = PARTS
      local layout = picture_layout.build(build_place(), WIDE_COLUMNS)
      expect.equal(layout.parts, PARTS, 'parts')
      expect.equal(#slice_calls, 2, 'asked twice')
      expect.deep_equal(slice_calls[1][4], UNWRAPPED_ROWS, 'unwrapped first')
      expect.deep_equal(slice_calls[2][4], ANCHOR_ROWS, 'then every row')
      expect.equal(slice_calls[2][2], layout.block, 'same block')
      expect.equal(slice_calls[2][3], START_COL, 'same start column')
      expect.deep_equal(slice_calls[2][5], layout.pan, 'same pan')
    end)

    spec.it('keeps one piece when no rows hold the slices', function()
      local layout = picture_layout.build(build_place(), WIDE_COLUMNS)
      expect.is_nil(layout.parts, 'parts')
      expect.equal(#slice_calls, 2, 'both sets of rows tried')
    end)

    spec.it('tries the rows once when none of them wraps', function()
      local place = build_place { unwrapped_rows = ANCHOR_ROWS }
      expect.is_nil(picture_layout.build(place, WIDE_COLUMNS).parts, 'parts')
      expect.equal(#slice_calls, 1, 'asked once')
    end)
  end)

  spec.describe('list_rows', function()
    spec.it('lists the anchor row of a picture in one piece', function()
      local place = build_place { anchor_row = 3 }
      expect.deep_equal(
        picture_layout.list_rows(place, { block = place.block }),
        { 3 },
        'rows'
      )
    end)

    spec.it('lists the last row of every part', function()
      local place = build_place()
      expect.deep_equal(
        picture_layout.list_rows(place, { block = place.block, parts = PARTS }),
        { 1, 3, 4 },
        'rows'
      )
    end)
  end)

  spec.describe('prepare', function()
    spec.it('asks for a picture in one piece once, in its room', function()
      local place = build_place()
      ---@type ImagePanProps
      local pan = { left_column = LEFT_COLUMN, full_columns = WIDE_COLUMNS }
      ---@type PictureLayoutProps
      local layout = {
        block = vim.tbl_extend('force', place.block, { width = WIDE_WIDTH }),
        pan = pan,
      }
      expect.truthy(picture_layout.prepare(place, layout), 'ready')
      expect.equal(#prepared_requests, 1, 'requests')
      local request = prepared_requests[1]
      expect.equal(request.buf, place.context_dto.buf, 'buffer')
      expect.equal(request.source, SOURCE, 'source')
      expect.equal(request.width_columns, WIDE_COLUMNS, 'width')
      expect.is_nil(request.slice, 'slice')
      expect.equal(request.pan, pan, 'pan')
      expect.truthy(request.is_drawing, 'drawing')
      expect.equal(request.max_columns, ROOM_COLUMNS, 'columns of its room')
      expect.equal(request.max_rows, MAX_ROWS, 'rows of its room')
    end)

    spec.it('asks for every part with its slice', function()
      local place = build_place()
      expect.truthy(
        picture_layout.prepare(place, { block = place.block, parts = PARTS }),
        'ready'
      )
      expect.equal(#prepared_requests, #PARTS, 'requests')
      for index, request in ipairs(prepared_requests) do
        expect.equal(request.slice, PARTS[index].slice, 'slice ' .. index)
        expect.equal(request.source, SOURCE, 'source ' .. index)
        expect.equal(request.width_columns, OWN_COLUMNS, 'width ' .. index)
        expect.is_nil(request.pan, 'pan ' .. index)
        expect.equal(request.max_columns, ROOM_COLUMNS, 'columns ' .. index)
        expect.equal(request.max_rows, MAX_ROWS, 'rows ' .. index)
      end
    end)

    spec.it('is not ready while one of the parts is not', function()
      local place = build_place()
      stub.replace(
        image_service,
        'prepare',
        ---@param request ImageRequestProps
        ---@return boolean
        function(request)
          prepared_requests[#prepared_requests + 1] = request
          return request.slice ~= PARTS[2].slice
        end
      )
      expect.falsy(
        picture_layout.prepare(place, { block = place.block, parts = PARTS }),
        'ready'
      )
      expect.equal(#prepared_requests, #PARTS, 'every part asked for')
    end)
  end)
end)
