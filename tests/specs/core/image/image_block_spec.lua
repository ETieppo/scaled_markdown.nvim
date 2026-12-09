local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local image_block = require 'scaled_markdown.core.image.image_block'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local buffer_factory = require 'helpers.buffer_factory'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local LINE = '  ![A cat](cat.png)'
local START_COL = 2
local END_COL = #LINE
---@type ImageArtProps
local ART = {
  positioned_image_id = 7,
  columns = 30,
  rows = 4,
  byte_count = 0,
  width = 100,
  height = 80,
}
local TAB_WIDTH = 8

---@param lines string[]
---@param revealed_rows? table<integer, boolean>
---@param edited_rows? table<integer, boolean>
---@return RenderContextProps<ModConfigProps>
local function build_context(lines, revealed_rows, edited_rows)
  local buf = buffer_factory.from_lines(lines)
  local writer = extmark_writer.new(
    buf,
    render_pipeline.namespace_id(),
    revealed_rows or {},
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
---@return boolean
local function render(context_dto)
  return image_block.render(context_dto, {
    row = 0,
    start_col = START_COL,
    end_col = END_COL,
    src = 'cat.png',
  })
end

spec.describe('image_block', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    stub.replace(image_service, 'is_available', function() return true end)
    stub.replace(image_service, 'request', function() return ART end)
    stub.replace(image_service, 'last_drawn', function() return nil end)
    stub.replace(
      image_source,
      'resolve',
      function() return { path = '/cat.png', reader = 'png', version = '0' } end
    )
  end)

  spec.it('covers the line and reserves rows for the picture', function()
    local context_dto = build_context { LINE }
    expect.truthy(render(context_dto), 'drawn')
    local extmark = extmark_reader.list(context_dto.buf)[1]
    expect.equal(extmark.details.virt_text_pos, 'overlay', 'overlay')
    expect.equal(
      vim.fn.strdisplaywidth(extmark_reader.virt_text_string(extmark.details)),
      START_COL + ART.columns,
      'covered width'
    )
    expect.equal(#extmark.details.virt_lines, ART.rows - 1, 'extra rows')
    expect.deep_equal(image_placement_registry.list(context_dto.buf), {
      {
        row = 0,
        col = START_COL,
        image_id = ART.positioned_image_id,
        picture = {
          source = { path = '/cat.png', reader = 'png', version = '0' },
        },
      },
    }, 'placement')
  end)

  spec.it('carries the cursor line band down its rows', function()
    local context_dto = build_context { LINE, 'after' }
    vim.wo.cursorline = true
    vim.wo.cursorlineopt = 'both'
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    render(context_dto)
    local rows = extmark_reader.list(context_dto.buf)[1].details.virt_lines
      or {}
    expect.equal(#rows, ART.rows - 1, 'extra rows')
    for index, row in ipairs(rows) do
      expect.deep_equal(
        row[#row - 1],
        { string.rep(' ', START_COL + ART.columns), '' },
        'under the picture, row ' .. index
      )
      expect.equal(row[#row][2], 'CursorLine', 'band, row ' .. index)
    end
    vim.wo.cursorline = false
  end)

  spec.it('keeps its rows plain when the cursor is elsewhere', function()
    local context_dto = build_context { LINE, 'after' }
    vim.wo.cursorline = true
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    render(context_dto)
    local rows = extmark_reader.list(context_dto.buf)[1].details.virt_lines
      or {}
    for _, row in ipairs(rows) do
      for _, chunk in ipairs(row) do
        expect.not_equal(chunk[2], 'CursorLine', 'no band')
      end
    end
    vim.wo.cursorline = false
  end)

  spec.it('leaves an image that shares its line with text', function()
    local context_dto = build_context { LINE .. ' and more' }
    expect.falsy(render(context_dto), 'drawn')
    expect.equal(#extmark_reader.list(context_dto.buf), 0, 'extmarks')
  end)

  spec.it('keeps the picture on a revealed line', function()
    local context_dto = build_context({ LINE }, { [0] = true })
    expect.truthy(render(context_dto), 'handled')
    expect.equal(
      #image_placement_registry.list(context_dto.buf),
      1,
      'placements'
    )
    expect.equal(
      extmark_reader.list(context_dto.buf)[1].details.virt_text_pos,
      'overlay',
      'source covered'
    )
  end)

  spec.it('shows the source of the line being edited', function()
    local context_dto = build_context({ LINE }, {}, { [0] = true })
    expect.truthy(render(context_dto), 'handled')
    local extmark = extmark_reader.list(context_dto.buf)[1]
    expect.equal(extmark.details.virt_text, nil, 'source not covered')
    expect.equal(#extmark.details.virt_lines, ART.rows - 1, 'rows kept')
    expect.equal(
      #image_placement_registry.list(context_dto.buf),
      0,
      'placements'
    )
  end)

  spec.it('hides the line of an image meant for the other theme', function()
    local background = vim.o.background
    vim.o.background = 'dark'
    stub.replace(image_service, 'is_available', function() return false end)
    local line = '![Card](card.svg#gh-light-mode-only)'
    local context_dto = build_context { line }
    local is_handled = image_block.render(context_dto, {
      row = 0,
      start_col = 0,
      end_col = #line,
      src = 'card.svg#gh-light-mode-only',
    })
    vim.o.background = background
    expect.truthy(is_handled, 'handled')
    expect.equal(
      extmark_reader.list(context_dto.buf)[1].details.conceal_lines,
      '',
      'line hidden'
    )
  end)

  spec.it('measures a tab indent in screen columns', function()
    ---@type ImageRequestProps?
    local seen_request = nil
    stub.replace(image_service, 'request', function(request)
      seen_request = request
      return ART
    end)
    local line = '\t![A cat](cat.png)'
    local context_dto = build_context { line }
    vim.bo[context_dto.buf].tabstop = TAB_WIDTH
    expect.truthy(
      image_block.render(context_dto, {
        row = 0,
        start_col = 1,
        end_col = #line,
        src = 'cat.png',
      }),
      'drawn'
    )
    expect.equal(
      seen_request and seen_request.max_columns,
      context_dto.text_area_width - TAB_WIDTH,
      'room after the tab'
    )
    local extmark = extmark_reader.list(context_dto.buf)[1]
    expect.equal(
      vim.fn.strdisplaywidth(extmark_reader.virt_text_string(extmark.details)),
      TAB_WIDTH + ART.columns,
      'covered width'
    )
  end)

  spec.it('conceals a line that would wrap so it takes one row', function()
    local line = '<img src="cat.png" alt="' .. string.rep('a', 200) .. '">'
    local context_dto = build_context { line }
    vim.wo[context_dto.win].wrap = true
    vim.wo[context_dto.win].conceallevel = 2
    expect.truthy(
      image_block.render(context_dto, {
        row = 0,
        start_col = 0,
        end_col = #line,
        src = 'cat.png',
      }),
      'drawn'
    )
    local concealed = vim.tbl_filter(
      function(extmark) return extmark.details.conceal == '' end,
      extmark_reader.list(context_dto.buf)
    )
    expect.equal(#concealed, 1, 'text concealed')
    expect.equal(concealed[1].details.end_col, #line, 'whole line')
  end)

  spec.it('keeps the label of a wrapping line without conceal', function()
    local line = '<img src="cat.png" alt="' .. string.rep('a', 200) .. '">'
    local context_dto = build_context { line }
    vim.wo[context_dto.win].wrap = true
    vim.wo[context_dto.win].conceallevel = 0
    expect.falsy(
      image_block.render(context_dto, {
        row = 0,
        start_col = 0,
        end_col = #line,
        src = 'cat.png',
      }),
      'drawn'
    )
  end)

  spec.it('fits the narrowest and shortest window showing it', function()
    ---@type ImageRequestProps?
    local seen_request = nil
    stub.replace(image_service, 'request', function(request)
      seen_request = request
      return ART
    end)
    local buf = build_context({ LINE }).buf
    local wide_win = vim.api.nvim_get_current_win()
    vim.cmd 'vsplit'
    local narrow_win = vim.api.nvim_get_current_win()
    vim.cmd 'split'
    local short_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_width(narrow_win, 30)
    vim.api.nvim_win_set_height(short_win, 6)
    vim.api.nvim_set_current_win(wide_win)
    local writer =
      extmark_writer.new(buf, render_pipeline.namespace_id(), {}, 0)
    local context_dto = render_context_builder.build(buf, wide_win, writer)
    context_dto.mod_config = {}
    local narrow_width = vim.api.nvim_win_get_width(narrow_win)
    local ok = render(context_dto)
    vim.cmd 'only'
    expect.truthy(ok, 'drawn')
    expect.truthy(
      context_dto.text_area_width > narrow_width,
      'the current window is the wider one'
    )
    expect.equal(
      seen_request and seen_request.max_columns,
      narrow_width - START_COL,
      'columns of the narrowest window'
    )
    expect.equal(
      seen_request and seen_request.max_rows,
      6 - 2,
      'rows of the shortest window'
    )
  end)

  spec.it('fits inside max_width when the window is wider', function()
    plugin_session.start { renderer = 'plain', enabled = false, max_width = 20 }
    ---@type ImageRequestProps?
    local seen_request = nil
    stub.replace(image_service, 'request', function(request)
      seen_request = request
      return ART
    end)
    local context_dto = build_context { LINE }
    expect.truthy(context_dto.text_area_width > 20, 'the window is wider')
    expect.truthy(render(context_dto), 'drawn')
    expect.equal(
      seen_request and seen_request.max_columns,
      20 - START_COL,
      'columns inside max_width'
    )
    context_dto.mod_config = { max_width = 12 }
    render(context_dto)
    expect.equal(
      seen_request and seen_request.max_columns,
      12 - START_COL,
      'the mod max_width wins'
    )
  end)

  spec.it('shows the label while the picture is converting', function()
    stub.replace(image_service, 'request', function() return nil end)
    expect.falsy(render(build_context { LINE }), 'drawn')
  end)

  spec.it('centers a markdown image inside a centered element', function()
    local lines = { '<p align="center">', '', '![A cat](cat.png)', '', '</p>' }
    local context_dto = build_context(lines)
    expect.truthy(
      image_block.render(
        context_dto,
        { row = 2, start_col = 0, end_col = #lines[3], src = 'cat.png' }
      ),
      'drawn'
    )
    expect.equal(
      image_placement_registry.list(context_dto.buf)[1].col_offset,
      math.floor((context_dto.text_area_width - ART.columns) / 2),
      'centered'
    )
  end)

  spec.it('keeps an image outside a centered element at its column', function()
    local context_dto = build_context { LINE }
    render(context_dto)
    expect.is_nil(
      image_placement_registry.list(context_dto.buf)[1].col_offset,
      'not centered'
    )
  end)

  spec.it('keeps the last size drawn while a new size converts', function()
    stub.replace(image_service, 'request', function() return nil end)
    stub.replace(image_service, 'last_drawn', function() return ART end)
    local context_dto = build_context { LINE }
    expect.truthy(render(context_dto), 'drawn')
    expect.equal(
      image_placement_registry.list(context_dto.buf)[1].image_id,
      ART.positioned_image_id,
      'old picture placed'
    )
  end)

  spec.it('shows the label when the new size fails', function()
    stub.replace(image_service, 'request', function() return false end)
    stub.replace(image_service, 'last_drawn', function() return ART end)
    expect.falsy(render(build_context { LINE }), 'drawn')
  end)

  spec.it('drops a picture drawn inside its own text', function()
    local context_dto = build_context { LINE }
    local buf = context_dto.buf
    for _, col in ipairs { START_COL - 1, START_COL + 4, END_COL } do
      image_placement_registry.add(
        buf,
        { row = 0, col = col, image_id = 1, is_inline = true }
      )
    end
    image_placement_registry.add(
      buf,
      { row = 1, col = START_COL + 4, image_id = 2 }
    )
    expect.truthy(render(context_dto), 'drawn')
    ---@type integer[]
    local inline_cols = {}
    for _, placement in ipairs(image_placement_registry.list(buf)) do
      if placement.is_inline then
        inline_cols[#inline_cols + 1] = placement.col
      end
    end
    expect.deep_equal(inline_cols, { START_COL - 1, END_COL }, 'kept')
    expect.equal(#image_placement_registry.list(buf), 4, 'other pictures')
  end)
end)
