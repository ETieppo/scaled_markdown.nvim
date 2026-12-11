local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local fake_pictures = require 'helpers.fake_pictures'
local picture_layout = require 'scaled_markdown.core.image.picture_layout'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_slices = require 'scaled_markdown.core.image.picture_slices'
local picture_view = require 'scaled_markdown.core.image.picture_view'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type string[]
local LINES = {
  'before',
  '```mermaid',
  'graph LR',
  '  A --> B',
  '  B --> C',
  '  C --> D',
  '```',
  'after',
}
local FIRST_ROW = 1
local LAST_ROW = 6
---@type integer[]
local ANCHOR_ROWS = { 1, 2, 3, 4, 5, 6 }
local PATH = '/cache/diagram.png'
---@type ImageSourceProps
local SOURCE = { path = PATH, reader = 'png', version = '1' }
local OWN_COLUMNS = 200
local OWN_WIDTH = '2000'
local SMALLER_COLUMNS = 160
local SMALLER_WIDTH = '1600'
local ROOM_COLUMNS = 80
local ROOM_WIDTH = '800'
local MAX_ROWS = 20
local STEP = picture_pan.STEP_COLUMNS
local SCHEDULE_WAIT_MS = 1000
---@type table<integer, integer>
local PART_COUNT_BY_COLUMNS = { [OWN_COLUMNS] = 4, [SMALLER_COLUMNS] = 2 }

---@param starts_fitted? boolean
---@return PicturePlaceProps
local function build_place(starts_fitted)
  local buf = buffer_factory.from_lines(LINES)
  local writer =
    extmark_writer.new(buf, render_pipeline.namespace_id(), {}, 0, nil, nil)
  local context_dto =
    render_context_builder.build(buf, vim.api.nvim_get_current_win(), writer)
  context_dto.mod_config = {}
  return {
    context_dto = context_dto,
    block = {
      first_row = FIRST_ROW,
      last_row = LAST_ROW,
      source = SOURCE,
      width = OWN_WIDTH,
      starts_fitted = starts_fitted,
    },
    start_col = 0,
    anchor_row = LAST_ROW,
    anchor_rows = ANCHOR_ROWS,
    unwrapped_rows = ANCHOR_ROWS,
    own_columns = OWN_COLUMNS,
    room_columns = ROOM_COLUMNS,
    max_rows = MAX_ROWS,
  }
end

---@param requests ImageRequestProps[]
---@return ImagePanProps[]
local function list_pans(requests)
  ---@type ImagePanProps[]
  local pans = {}
  for index, request in ipairs(requests) do
    pans[index] = request.pan
  end
  return pans
end

local function install_slices()
  stub.replace(
    picture_slices,
    'resolve',
    ---@param anchor_rows integer[]
    ---@param pan ImagePanProps?
    ---@return PictureBlockPartProps[]?
    function(_, _, _, anchor_rows, pan)
      local count = pan and PART_COUNT_BY_COLUMNS[pan.full_columns]
      if not count then return nil end
      ---@type PictureBlockPartProps[]
      local parts = {}
      for index = 1, count do
        local row = anchor_rows[#anchor_rows - count + index]
        parts[index] = {
          first_row = row,
          last_row = row,
          slice = { top_row = index - 1, rows = 1 },
        }
      end
      return parts
    end
  )
end

---@param win integer
---@param row integer
local function put_cursor(win, row)
  vim.api.nvim_win_set_cursor(win, { row + 1, 0 })
end

---@param win integer
---@return integer
local function cursor_row(win)
  local line = vim.api.nvim_win_get_cursor(win)[1]
  return line - 1
end

local function run_scheduled()
  local is_done = false
  vim.schedule(function() is_done = true end)
  vim.wait(SCHEDULE_WAIT_MS, function() return is_done end)
end

spec.describe('picture_view', function()
  ---@type ImageRequestProps[]
  local prepared_requests

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    prepared_requests = select(2, fake_pictures.install())
  end)

  spec.describe('resolve', function()
    spec.it('lays out a picture without a size of its own as it is', function()
      local place = build_place()
      place.own_columns = nil
      local layout = picture_view.resolve(place)
      expect.equal(layout.block, place.block, 'block')
      expect.is_nil(layout.pan, 'pan')
      expect.is_nil(layout.parts, 'parts')
      expect.is_nil(
        picture_zoom.shown_columns(place.context_dto.buf, PATH),
        'size shown'
      )
      expect.equal(#prepared_requests, 0, 'prepared')
    end)

    spec.it('shows a picture wider than its room at its own size', function()
      local place = build_place()
      local layout = picture_view.resolve(place)
      expect.equal(layout.block, place.block, 'block')
      expect.deep_equal(
        layout.pan,
        { left_column = 0, full_columns = OWN_COLUMNS },
        'pan'
      )
      expect.equal(
        picture_zoom.shown_columns(place.context_dto.buf, PATH),
        OWN_COLUMNS,
        'size shown'
      )
      expect.equal(#prepared_requests, 0, 'prepared')
    end)

    spec.it('shows a picture that asks for it fitted to its room', function()
      local place = build_place(true)
      local layout = picture_view.resolve(place)
      expect.equal(layout.block.width, ROOM_WIDTH, 'width')
      expect.is_nil(layout.pan, 'pan')
      expect.equal(
        picture_zoom.shown_columns(place.context_dto.buf, PATH),
        ROOM_COLUMNS,
        'size shown'
      )
    end)

    spec.it('shows a picture that fits its room whole', function()
      local place = build_place()
      place.own_columns = ROOM_COLUMNS - 1
      local layout = picture_view.resolve(place)
      expect.equal(layout.block, place.block, 'block')
      expect.is_nil(layout.pan, 'pan')
      expect.equal(
        picture_zoom.shown_columns(place.context_dto.buf, PATH),
        ROOM_COLUMNS - 1,
        'size shown'
      )
    end)

    spec.it('shows the part the picture was moved to', function()
      local place = build_place()
      picture_view.resolve(place)
      picture_pan.step(place.context_dto.buf, PATH, 2)
      expect.deep_equal(
        picture_view.resolve(place).pan,
        { left_column = STEP * 2, full_columns = OWN_COLUMNS },
        'pan'
      )
    end)

    spec.it('keeps the size it shows until the next one is ready', function()
      local place = build_place()
      local buf = place.context_dto.buf
      picture_view.resolve(place)
      picture_pan.step(buf, PATH, 2)
      picture_zoom.step(buf, PATH, -1)
      fake_pictures.is_prepared = false
      local layout = picture_view.resolve(place)
      expect.equal(layout.block, place.block, 'block at the old size')
      expect.deep_equal(
        layout.pan,
        { left_column = STEP * 2, full_columns = OWN_COLUMNS },
        'old size where it was'
      )
      expect.equal(
        picture_zoom.shown_columns(buf, PATH),
        OWN_COLUMNS,
        'size shown'
      )
      expect.equal(#prepared_requests, 1, 'new size asked for')
      expect.equal(prepared_requests[1].width_columns, SMALLER_COLUMNS, 'width')
      expect.deep_equal(
        prepared_requests[1].pan,
        { left_column = 5, full_columns = SMALLER_COLUMNS },
        'around the same middle'
      )
    end)

    spec.it('shows the next size around the same middle once ready', function()
      local place = build_place()
      local buf = place.context_dto.buf
      picture_view.resolve(place)
      picture_pan.step(buf, PATH, 5)
      picture_zoom.step(buf, PATH, -1)
      local layout = picture_view.resolve(place)
      expect.equal(layout.block.width, SMALLER_WIDTH, 'width')
      expect.deep_equal(
        layout.pan,
        { left_column = 24, full_columns = SMALLER_COLUMNS },
        'pan'
      )
      expect.equal(
        picture_zoom.shown_columns(buf, PATH),
        SMALLER_COLUMNS,
        'size shown'
      )
      expect.deep_equal(
        picture_view.resolve(place).pan,
        layout.pan,
        'pan the next time'
      )
      picture_pan.step(buf, PATH, 1)
      expect.deep_equal(
        picture_view.resolve(place).pan,
        { left_column = 24 + STEP, full_columns = SMALLER_COLUMNS },
        'moved on from there'
      )
    end)
  end)

  spec.describe('resolve of a picture cut into slices', function()
    spec.before_each(install_slices)

    spec.it(
      'moves the cursor to the slice of its part when zooming in',
      function()
        local place = build_place()
        local buf, win = place.context_dto.buf, place.context_dto.win
        picture_view.resolve(place)
        picture_zoom.step(buf, PATH, -1)
        expect.deep_equal(
          picture_layout.list_rows(place, picture_view.resolve(place)),
          { 5, 6 },
          'two slices'
        )
        put_cursor(win, 5)
        picture_zoom.step(buf, PATH, 1)
        expect.deep_equal(
          picture_layout.list_rows(place, picture_view.resolve(place)),
          { 3, 4, 5, 6 },
          'four slices'
        )
        run_scheduled()
        expect.equal(cursor_row(win), 3, 'first slice again')
      end
    )

    spec.it(
      'moves the cursor to the slice of its part when zooming out',
      function()
        local place = build_place()
        local buf, win = place.context_dto.buf, place.context_dto.win
        picture_view.resolve(place)
        put_cursor(win, 5)
        picture_zoom.step(buf, PATH, -1)
        picture_view.resolve(place)
        run_scheduled()
        expect.equal(cursor_row(win), 6, 'lower half')
      end
    )

    spec.it('leaves the cursor where it is until the size is ready', function()
      local place = build_place()
      local buf, win = place.context_dto.buf, place.context_dto.win
      picture_view.resolve(place)
      put_cursor(win, 5)
      picture_zoom.step(buf, PATH, -1)
      fake_pictures.is_prepared = false
      picture_view.resolve(place)
      run_scheduled()
      expect.equal(cursor_row(win), 5, 'row')
    end)

    spec.it('leaves a cursor that is not on the picture alone', function()
      local place = build_place()
      local buf, win = place.context_dto.buf, place.context_dto.win
      picture_view.resolve(place)
      put_cursor(win, 2)
      picture_zoom.step(buf, PATH, -1)
      picture_view.resolve(place)
      run_scheduled()
      expect.equal(cursor_row(win), 2, 'row')
    end)

    spec.it('moves no cursor once another window is the current one', function()
      local place = build_place()
      local buf, win = place.context_dto.buf, place.context_dto.win
      picture_view.resolve(place)
      put_cursor(win, 5)
      picture_zoom.step(buf, PATH, -1)
      picture_view.resolve(place)
      vim.cmd.split()
      local other_win = vim.api.nvim_get_current_win()
      put_cursor(other_win, 2)
      run_scheduled()
      expect.equal(cursor_row(other_win), 2, 'current window')
      vim.api.nvim_win_close(other_win, true)
    end)

    spec.it(
      'moves no cursor while another window is the current one',
      function()
        local place = build_place()
        local buf, win = place.context_dto.buf, place.context_dto.win
        picture_view.resolve(place)
        put_cursor(win, 5)
        vim.cmd.split()
        local other_win = vim.api.nvim_get_current_win()
        put_cursor(other_win, 5)
        picture_zoom.step(buf, PATH, -1)
        picture_view.resolve(place)
        run_scheduled()
        expect.equal(cursor_row(win), 5, 'window of the picture')
        expect.equal(cursor_row(other_win), 5, 'current window')
      end
    )
  end)

  spec.describe('prepare_nearby', function()
    spec.it(
      'prepares nothing for a picture without a size of its own',
      function()
        local place = build_place()
        local layout = picture_view.resolve(place)
        picture_pan.step(place.context_dto.buf, PATH, 2)
        place.own_columns = nil
        picture_view.prepare_nearby(place, layout)
        expect.equal(#prepared_requests, 0, 'prepared')
      end
    )

    spec.it('prepares nothing before a size is shown', function()
      local place = build_place()
      local buf = place.context_dto.buf
      picture_zoom.resolve(buf, PATH, OWN_COLUMNS, ROOM_COLUMNS, false)
      picture_pan.resolve(buf, PATH, OWN_COLUMNS - ROOM_COLUMNS)
      picture_view.prepare_nearby(
        place,
        picture_layout.build(place, OWN_COLUMNS, 0)
      )
      expect.equal(#prepared_requests, 0, 'prepared')
    end)

    spec.it('prepares the parts one and two steps to either side', function()
      local place = build_place()
      picture_view.resolve(place)
      picture_pan.step(place.context_dto.buf, PATH, 2)
      picture_view.prepare_nearby(place, picture_view.resolve(place))
      expect.deep_equal(vim.list_slice(list_pans(prepared_requests), 1, 4), {
        { left_column = STEP * 3, full_columns = OWN_COLUMNS },
        { left_column = STEP, full_columns = OWN_COLUMNS },
        { left_column = STEP * 4, full_columns = OWN_COLUMNS },
        { left_column = 0, full_columns = OWN_COLUMNS },
      }, 'nearest first')
      expect.equal(prepared_requests[1].max_columns, ROOM_COLUMNS, 'room')
      expect.equal(prepared_requests[1].max_rows, MAX_ROWS, 'rows')
      expect.equal(prepared_requests[1].source, SOURCE, 'source')
    end)

    spec.it(
      'prepares no parts to the side of a layout without a pan',
      function()
        local place = build_place()
        picture_view.resolve(place)
        picture_pan.step(place.context_dto.buf, PATH, 2)
        picture_view.prepare_nearby(place, { block = place.block })
        expect.deep_equal(
          list_pans(prepared_requests),
          { { left_column = 5, full_columns = SMALLER_COLUMNS } },
          'only the next size'
        )
      end
    )

    spec.it('prepares one size larger and one smaller', function()
      local place = build_place()
      local buf = place.context_dto.buf
      picture_view.resolve(place)
      picture_zoom.step(buf, PATH, -1)
      picture_view.resolve(place)
      picture_pan.step(buf, PATH, 2)
      local layout = picture_view.resolve(place)
      prepared_requests = select(2, fake_pictures.install())
      picture_view.prepare_nearby(place, layout)
      expect.deep_equal(vim.list_slice(list_pans(prepared_requests), 5), {
        { left_column = 30, full_columns = OWN_COLUMNS },
        { left_column = 5, full_columns = 128 },
      }, 'larger first, around the same middle')
      expect.equal(prepared_requests[5].width_columns, OWN_COLUMNS, 'larger')
      expect.equal(prepared_requests[6].width_columns, 128, 'smaller')
    end)

    spec.it(
      'prepares only the next size of a picture fitted to its room',
      function()
        local place = build_place(true)
        picture_view.prepare_nearby(place, picture_view.resolve(place))
        expect.deep_equal(
          list_pans(prepared_requests),
          { { left_column = 10, full_columns = 100 } },
          'one step larger'
        )
      end
    )
  end)
end)
