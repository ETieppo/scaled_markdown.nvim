local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local fake_pictures = require 'helpers.fake_pictures'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_block = require 'scaled_markdown.core.image.picture_block'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local image_service = require 'scaled_markdown.core.image.image_service'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

---@type string[]
local LINES =
  { 'before', '```mermaid', 'graph LR', '  A --> B', '```', 'after' }
local FIRST_ROW = 1
local LAST_ROW = 4
---@type ImageSourceProps
local SOURCE = { path = '/cache/diagram.png', reader = 'png', version = '1' }

local TALL_CONTENT_ROWS = 20
local TALL_LAST_ROW = TALL_CONTENT_ROWS + 1
local TALL_WIDTH = 300
local TALL_ROWS = 120
---@type CellSizeProps
local CELL_SIZE = { width = 10, height = 20 }

---@param indent string
---@return string[]
local function build_tall_lines(indent)
  ---@type string[]
  local lines = { indent .. '```mermaid' }
  for index = 1, TALL_CONTENT_ROWS do
    lines[#lines + 1] = indent .. '  A' .. index .. ' --> B'
  end
  lines[#lines + 1] = indent .. '```'
  lines[#lines + 1] = 'after'
  return lines
end

---@return ImageSourceProps
local function write_tall_picture()
  local path = vim.fs.joinpath(vim.fn.tempname(), 'tall.png')
  generated_cache_folder.write_png(
    path,
    TALL_WIDTH,
    TALL_ROWS * CELL_SIZE.height
  )
  stub.replace(terminal_cell_size, 'resolve', function() return CELL_SIZE end)
  return { path = path, reader = 'png', version = '1' }
end

---@param lines string[]
---@param edited_rows? table<integer, boolean>
---@return RenderContextProps<ModConfigProps>
local function build_context(lines, edited_rows)
  local buf = buffer_factory.from_lines(lines)
  vim.wo.conceallevel = 2
  local writer = extmark_writer.new(
    buf,
    render_pipeline.namespace_id(),
    {},
    0,
    nil,
    edited_rows
  )
  local context_dto =
    render_context_builder.build(buf, vim.api.nvim_get_current_win(), writer)
  context_dto.mod_config = {}
  return context_dto
end

---@param context_dto RenderContextProps<ModConfigProps>
---@param first_row? integer
---@return boolean
local function render(context_dto, first_row)
  return picture_block.render(context_dto, {
    first_row = first_row or FIRST_ROW,
    last_row = LAST_ROW,
    source = SOURCE,
    width = '300',
  })
end

---@param buf integer
---@return integer[]
local function hidden_rows(buf)
  ---@type integer[]
  local rows = {}
  for _, extmark in ipairs(extmark_reader.list(buf)) do
    if extmark.details.conceal_lines then rows[#rows + 1] = extmark.row end
  end
  table.sort(rows)
  return rows
end

spec.describe('picture_block', function()
  ---@type ImageRequestProps[]
  local requests
  ---@type ImageRequestProps[]
  local prepared_requests

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    requests, prepared_requests = fake_pictures.install()
  end)

  spec.it('draws the picture on the last row and hides the rest', function()
    local context_dto = build_context(LINES)
    expect.truthy(render(context_dto), 'drawn')
    expect.deep_equal(hidden_rows(context_dto.buf), { 1, 2, 3 }, 'hidden')
    local placement = image_placement_registry.list(context_dto.buf)[1]
    expect.equal(placement.row, LAST_ROW, 'row')
    expect.equal(placement.hidden_from_row, FIRST_ROW, 'hidden from')
    expect.deep_equal(placement.picture.source, SOURCE, 'source')
    expect.deep_equal(requests[1].source, SOURCE, 'requested')
    expect.equal(requests[1].width_columns, 30, 'width')
    local cover = extmark_reader.on_row(context_dto.buf, LAST_ROW)[1]
    expect.equal(cover.details.virt_text_pos, 'overlay', 'fence covered')
    expect.equal(
      #cover.details.virt_lines,
      fake_pictures.ART.rows - 1,
      'rows below'
    )
  end)

  spec.it('draws a block of one row without hiding anything', function()
    local context_dto = build_context(LINES)
    expect.truthy(render(context_dto, LAST_ROW), 'drawn')
    expect.deep_equal(hidden_rows(context_dto.buf), {}, 'hidden')
    expect.is_nil(
      image_placement_registry.list(context_dto.buf)[1].hidden_from_row,
      'hidden from'
    )
  end)

  spec.it('shows the source while any of its rows is edited', function()
    local context_dto = build_context(LINES, { [2] = true })
    expect.truthy(
      picture_block.is_edited(context_dto, FIRST_ROW, LAST_ROW),
      'edited'
    )
    expect.falsy(render(context_dto), 'drawn')
    expect.equal(#extmark_reader.list(context_dto.buf), 0, 'extmarks')
    expect.equal(#requests, 0, 'requests')
  end)

  spec.it('keeps the source where lines cannot be hidden', function()
    local context_dto = build_context(LINES)
    vim.wo.conceallevel = 0
    expect.falsy(render(context_dto), 'drawn')
    expect.equal(#extmark_reader.list(context_dto.buf), 0, 'extmarks')
  end)

  spec.it('keeps the marker of a quote in front of the picture', function()
    local context_dto =
      build_context { '> ```mermaid', '> graph LR', '> ```', 'after' }
    expect.truthy(
      picture_block.render(
        context_dto,
        { first_row = 0, last_row = 2, source = SOURCE }
      ),
      'drawn'
    )
    expect.equal(
      image_placement_registry.list(context_dto.buf)[1].col,
      2,
      'after the marker'
    )
  end)

  spec.it('hangs off the last row it may use and hides the rest', function()
    local context_dto = build_context(LINES)
    expect.truthy(
      picture_block.render(context_dto, {
        first_row = FIRST_ROW,
        last_row = LAST_ROW,
        anchor_last_row = LAST_ROW - 1,
        prefix = '',
        source = SOURCE,
      }),
      'drawn'
    )
    local placement = image_placement_registry.list(context_dto.buf)[1]
    expect.equal(placement.row, LAST_ROW - 1, 'row')
    expect.equal(placement.col, 0, 'column of the fence')
    expect.equal(placement.hidden_from_row, FIRST_ROW, 'hidden from')
    expect.equal(placement.hidden_until_row, LAST_ROW, 'hidden until')
    expect.deep_equal(hidden_rows(context_dto.buf), { 1, 2, 4 }, 'hidden')
  end)

  spec.it('skips rows that do not start like the last one', function()
    local context_dto = build_context {
      '  ```mermaid',
      '  graph LR',
      '',
      '  ```',
      'after',
    }
    expect.truthy(
      picture_block.render(context_dto, {
        first_row = 0,
        last_row = 3,
        anchor_last_row = 2,
        prefix = '  ',
        source = SOURCE,
      }),
      'drawn'
    )
    local placement = image_placement_registry.list(context_dto.buf)[1]
    expect.equal(placement.row, 1, 'row with the indent')
    expect.deep_equal(hidden_rows(context_dto.buf), { 0, 2, 3 }, 'hidden')
  end)

  spec.it('prefers a row that fits the window to one that wraps', function()
    local long_row = '  A --> ' .. string.rep('B', vim.o.columns)
    local context_dto = build_context {
      '```mermaid',
      'graph LR',
      long_row,
      '```',
      'after',
    }
    vim.wo.wrap = true
    expect.truthy(
      picture_block.render(context_dto, {
        first_row = 0,
        last_row = 3,
        anchor_first_row = 1,
        anchor_last_row = 2,
        prefix = '',
        source = SOURCE,
      }),
      'drawn'
    )
    local placement = image_placement_registry.list(context_dto.buf)[1]
    expect.equal(placement.row, 1, 'the short row')
    expect.equal(placement.hidden_until_row, 3, 'hidden until')
    expect.deep_equal(hidden_rows(context_dto.buf), { 0, 2, 3 }, 'hidden')
  end)

  spec.it('never hangs from a fence, even when every row wraps', function()
    local long_row = string.rep('x', vim.o.columns + 5)
    local context_dto = build_context { '```math', long_row, '```', 'after' }
    vim.wo.wrap = true
    expect.truthy(
      picture_block.render(context_dto, {
        first_row = 0,
        last_row = 2,
        anchor_first_row = 1,
        anchor_last_row = 1,
        prefix = '',
        source = SOURCE,
      }),
      'drawn'
    )
    local placement = image_placement_registry.list(context_dto.buf)[1]
    expect.equal(placement.row, 1, 'the source row')
    expect.deep_equal(hidden_rows(context_dto.buf), { 0, 2 }, 'hidden')
  end)

  spec.it('keeps the source when no row can hold the picture', function()
    local context_dto = build_context { '  ```mermaid', '', '  ```', 'after' }
    expect.falsy(
      picture_block.render(context_dto, {
        first_row = 1,
        last_row = 2,
        anchor_last_row = 1,
        prefix = '  ',
        source = SOURCE,
      }),
      'drawn'
    )
    expect.equal(#extmark_reader.list(context_dto.buf), 0, 'extmarks')
  end)

  spec.describe('wider than its room', function()
    local WIDE_COLUMNS = 200

    ---@param width_pixels integer
    ---@return ImageSourceProps
    local function write_wide_picture(width_pixels)
      local path = vim.fs.joinpath(vim.fn.tempname(), 'wide.png')
      generated_cache_folder.write_png(path, width_pixels, CELL_SIZE.height * 2)
      stub.replace(
        terminal_cell_size,
        'resolve',
        function() return CELL_SIZE end
      )
      return { path = path, reader = 'png', version = '1' }
    end

    ---@param context_dto RenderContextProps<ModConfigProps>
    ---@param source ImageSourceProps
    ---@param width? string
    ---@param starts_fitted? boolean
    ---@return boolean
    local function render_wide(context_dto, source, width, starts_fitted)
      return picture_block.render(context_dto, {
        first_row = FIRST_ROW,
        last_row = LAST_ROW,
        source = source,
        width = width,
        starts_fitted = starts_fitted,
      })
    end

    spec.it('shows the left part of a formula at its full size', function()
      local source = write_wide_picture(WIDE_COLUMNS * CELL_SIZE.width)
      local context_dto = build_context(LINES)
      expect.truthy(render_wide(context_dto, source), 'drawn')
      local request = requests[#requests]
      expect.deep_equal(
        request.pan,
        { left_column = 0, full_columns = WIDE_COLUMNS },
        'pan'
      )
      expect.truthy(picture_pan.can_pan(context_dto.buf, source.path), 'pans')
    end)

    spec.it('asks for the part the picture was moved to', function()
      local source = write_wide_picture(WIDE_COLUMNS * CELL_SIZE.width)
      local context_dto = build_context(LINES)
      render_wide(context_dto, source)
      picture_pan.step(context_dto.buf, source.path, 2)
      render_wide(context_dto, source)
      expect.equal(
        requests[#requests].pan.left_column,
        picture_pan.STEP_COLUMNS * 2,
        'left column'
      )
    end)

    spec.it('prepares the parts one and two steps to either side', function()
      local source = write_wide_picture(WIDE_COLUMNS * CELL_SIZE.width)
      local context_dto = build_context(LINES)
      render_wide(context_dto, source)
      picture_pan.step(context_dto.buf, source.path, 2)
      prepared_requests = select(2, fake_pictures.install())
      render_wide(context_dto, source)
      ---@type integer[]
      local left_columns = {}
      for _, request in ipairs(prepared_requests) do
        left_columns[#left_columns + 1] = request.pan.left_column
      end
      local step = picture_pan.STEP_COLUMNS
      expect.deep_equal(
        vim.list_slice(left_columns, 1, 4),
        { step * 3, step, step * 4, 0 },
        'nearest first'
      )
      expect.equal(
        prepared_requests[5].pan.full_columns,
        WIDE_COLUMNS / picture_zoom.STEP_RATIO,
        'then one step smaller'
      )
      expect.equal(#prepared_requests, 5, 'and nothing larger than its size')
      local shown = requests[#requests]
      local prepared = prepared_requests[1]
      expect.equal(prepared.max_columns, shown.max_columns, 'same room')
      expect.equal(prepared.width_columns, shown.width_columns, 'same width')
      expect.deep_equal(prepared.source, shown.source, 'same picture')
    end)

    spec.it('prepares nothing for a picture that fits', function()
      local source = write_wide_picture(20 * CELL_SIZE.width)
      render_wide(build_context(LINES), source)
      expect.equal(#prepared_requests, 0, 'prepared')
    end)

    spec.it('starts a picture that asks for it fitted to its room', function()
      local source = write_wide_picture(WIDE_COLUMNS * CELL_SIZE.width)
      local context_dto = build_context(LINES)
      render_wide(context_dto, source, nil, true)
      local request = requests[#requests]
      expect.is_nil(request.pan, 'pan')
      expect.equal(request.width_columns, request.max_columns, 'fills its room')
      expect.falsy(picture_pan.can_pan(context_dto.buf, source.path), 'pans')
      expect.truthy(
        picture_zoom.can_zoom(context_dto.buf, source.path),
        'zooms'
      )
    end)

    spec.it('shows the size it has until the next one is ready', function()
      local source = write_wide_picture(WIDE_COLUMNS * CELL_SIZE.width)
      local context_dto = build_context(LINES)
      local buf = context_dto.buf
      render_wide(context_dto, source, nil, true)
      local room = requests[#requests].max_columns
      picture_zoom.step(buf, source.path, 1)
      fake_pictures.is_prepared = false
      local first_asked = #prepared_requests + 1
      render_wide(context_dto, source, nil, true)
      expect.equal(requests[#requests].width_columns, room, 'old size shown')
      local zoomed_columns = prepared_requests[first_asked].width_columns or 0
      expect.at_least(zoomed_columns, room + 1, 'new size asked for')
      fake_pictures.is_prepared = true
      render_wide(context_dto, source, nil, true)
      local request = requests[#requests]
      expect.equal(request.pan.full_columns, zoomed_columns, 'new size shown')
      expect.equal(
        request.pan.left_column,
        math.floor((zoomed_columns - room) / 2 + 0.5),
        'on its middle'
      )
      expect.equal(
        picture_zoom.shown_columns(buf, source.path),
        zoomed_columns,
        'remembered'
      )
    end)

    spec.it('pans a diagram by the width it asks for', function()
      local source = write_wide_picture(100)
      local context_dto = build_context(LINES)
      render_wide(context_dto, source, tostring(WIDE_COLUMNS * 10))
      expect.equal(requests[#requests].pan.full_columns, WIDE_COLUMNS, 'width')
    end)

    spec.it('leaves a picture that fits alone', function()
      local source = write_wide_picture(20 * CELL_SIZE.width)
      local context_dto = build_context(LINES)
      expect.truthy(render_wide(context_dto, source), 'drawn')
      expect.is_nil(requests[#requests].pan, 'pan')
      expect.falsy(picture_pan.can_pan(context_dto.buf, source.path), 'pans')
    end)
  end)

  spec.describe('taller than the window', function()
    ---@param context_dto RenderContextProps<ModConfigProps>
    ---@param source ImageSourceProps
    ---@return boolean
    local function render_tall(context_dto, source)
      return picture_block.render(context_dto, {
        first_row = 0,
        last_row = TALL_LAST_ROW,
        source = source,
        width = tostring(TALL_WIDTH),
      })
    end

    spec.it('draws slices on the last rows and hides the others', function()
      local source = write_tall_picture()
      local context_dto = build_context(build_tall_lines '')
      expect.truthy(render_tall(context_dto, source), 'drawn')
      local placements = image_placement_registry.list(context_dto.buf)
      expect.equal(#placements, 8, 'slices')
      expect.equal(placements[1].row, TALL_LAST_ROW - 7, 'first anchor')
      expect.equal(placements[1].hidden_from_row, 0, 'hidden from')
      expect.equal(placements[8].row, TALL_LAST_ROW, 'last anchor')
      expect.is_nil(placements[8].hidden_from_row, 'nothing hidden by it')
      expect.equal(#hidden_rows(context_dto.buf), TALL_LAST_ROW - 7, 'hidden')
      local next_top_row = 0
      for _, request in ipairs(vim.list_slice(requests, #requests - 7)) do
        expect.equal(request.slice.top_row, next_top_row, 'top row')
        expect.equal(request.width_columns, 30, 'width')
        next_top_row = next_top_row + request.slice.rows
      end
      expect.equal(next_top_row, TALL_ROWS, 'rows covered')
    end)

    spec.it(
      'keeps the cursor on its part of a picture that is zoomed',
      function()
        local path = vim.fs.joinpath(vim.fn.tempname(), 'map.png')
        generated_cache_folder.write_png(
          path,
          2000,
          TALL_ROWS * CELL_SIZE.height
        )
        stub.replace(
          terminal_cell_size,
          'resolve',
          function() return CELL_SIZE end
        )
        local context_dto = build_context(build_tall_lines '')
        local buf = context_dto.buf
        ---@type PictureBlockProps
        local block = {
          first_row = 0,
          last_row = TALL_LAST_ROW,
          source = { path = path, reader = 'png', version = '1' },
          width = '2000',
          starts_fitted = true,
        }
        picture_block.render(context_dto, block)
        local fitted_placements = image_placement_registry.list(buf)
        local fitted_count = #fitted_placements
        vim.api.nvim_win_set_cursor(0, { fitted_placements[1].row + 1, 0 })
        picture_zoom.step(buf, path, 1)
        picture_block.render(context_dto, block)
        local placements = image_placement_registry.list(buf)
        local first_zoomed = placements[fitted_count + 1]
        expect.at_least(
          #placements - fitted_count,
          fitted_count + 1,
          'more parts'
        )
        expect.not_equal(first_zoomed.row, fitted_placements[1].row, 'moved up')
        vim.wait(
          1000,
          function()
            return vim.api.nvim_win_get_cursor(0)[1] == first_zoomed.row + 1
          end
        )
        expect.equal(
          vim.api.nvim_win_get_cursor(0)[1],
          first_zoomed.row + 1,
          'cursor on the first part again'
        )
      end
    )

    spec.it('keeps every slice at the column of the fence', function()
      local source = write_tall_picture()
      local context_dto = build_context(build_tall_lines '> ')
      expect.truthy(render_tall(context_dto, source), 'drawn')
      for _, placement in ipairs(image_placement_registry.list(context_dto.buf)) do
        expect.equal(placement.col, 2, 'after the marker')
      end
    end)

    spec.it('asks for the slices of a drawing as a drawing', function()
      local source = write_tall_picture()
      local context_dto = build_context(build_tall_lines '')
      picture_block.render(context_dto, {
        first_row = 0,
        last_row = TALL_LAST_ROW,
        source = source,
        width = tostring(TALL_WIDTH),
        is_drawing = true,
      })
      expect.at_least(#requests, 8, 'slices requested')
      for _, request in ipairs(requests) do
        expect.truthy(request.is_drawing, 'drawing')
      end
    end)

    spec.it('draws nothing until every slice is ready', function()
      local source = write_tall_picture()
      local context_dto = build_context(build_tall_lines '')
      stub.replace(image_service, 'last_drawn', function() return nil end)
      stub.replace(
        image_service,
        'request',
        ---@param request ImageRequestProps
        function(request)
          requests[#requests + 1] = request
          return request.slice.top_row == 0 and fake_pictures.ART or nil
        end
      )
      expect.falsy(render_tall(context_dto, source), 'drawn')
      expect.equal(#requests, 8, 'every slice requested')
      expect.equal(#extmark_reader.list(context_dto.buf), 0, 'extmarks')
    end)

    spec.it('fits the window when the block has too few rows', function()
      local source = write_tall_picture()
      local context_dto = build_context(LINES)
      expect.truthy(
        picture_block.render(context_dto, {
          first_row = FIRST_ROW,
          last_row = LAST_ROW,
          source = source,
          width = tostring(TALL_WIDTH),
        }),
        'drawn'
      )
      expect.equal(
        #image_placement_registry.list(context_dto.buf),
        1,
        'one picture'
      )
      expect.is_nil(requests[1].slice, 'whole picture')
    end)
  end)
end)
