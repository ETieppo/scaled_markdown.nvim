local expect = require 'harness.assertions'
local fake_pictures = require 'helpers.fake_pictures'
local image_service = require 'scaled_markdown.core.image.image_service'
local inline_picture = require 'scaled_markdown.core.image.inline_picture'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local table_cell_builder =
  require 'scaled_markdown.mods.table.table_cell_builder'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local BUF = 7
local SPAN_PATTERN = '%$([^$]+)%$'
local SPAN_HIGHLIGHT = 'SpanText'
local FIRST_IMAGE_ID = 11
local SECOND_IMAGE_ID = 12
local READER_ERROR = 'span reader failed'
---@type TableCellLimitsProps
local LIMITS = { max_columns = 20, max_rows = 6 }

---@param span_text string
---@return ImageSourceProps
local function picture_source(span_text)
  return { path = span_text, reader = 'png', version = '0' }
end

---@param span_text string
---@param start_index integer
---@param end_index integer
---@return InlineSpanProps
local function build_span(span_text, start_index, end_index)
  return {
    start_index = start_index,
    end_index = end_index,
    text = span_text,
    chunks = { { span_text, SPAN_HIGHLIGHT } },
    request_picture = function() return picture_source(span_text) end,
  }
end

---@param text string
---@return InlineSpanProps[]
local function read_dollar_spans(text)
  ---@type InlineSpanProps[]
  local spans = {}
  ---@type integer?, integer?, string?
  local start_index, end_index, span_text = text:find(SPAN_PATTERN)
  while start_index and end_index and span_text do
    spans[#spans + 1] = build_span(span_text, start_index, end_index)
    start_index, end_index, span_text = text:find(SPAN_PATTERN, end_index + 1)
  end
  return spans
end

---@param source_text string
---@param inline_spans? fun(text: string): InlineSpanProps[]
---@param resolve_limits? fun(): TableCellLimitsProps
---@return TableCellProps
local function build_cell(source_text, inline_spans, resolve_limits)
  local build = table_cell_builder.new(
    { buf = BUF, inline_spans = inline_spans or read_dollar_spans },
    resolve_limits or function() return LIMITS end
  )
  return build(source_text)
end

---@param text string
---@param highlight? string
---@return TableCellSegmentProps
local function text_segment(text, highlight)
  return { text = text, is_code = false, highlight = highlight }
end

---@param image_id integer
---@param columns integer
---@param rows integer
---@return ImageArtProps
local function build_art(image_id, columns, rows)
  return vim.tbl_extend('force', fake_pictures.ART, {
    positioned_image_id = image_id,
    columns = columns,
    rows = rows,
  })
end

---@param art_by_span_text table<string, ImageArtProps>
---@return CallArgumentsProps[] loads
local function draw_pictures(art_by_span_text)
  stub.replace(image_service, 'is_available', function() return true end)
  stub.replace(
    inline_picture,
    'load',
    ---@param source ImageSourceProps
    ---@return ImageArtProps?
    function(_, source) return art_by_span_text[source.path] end
  )
  return stub.spy(inline_picture, 'load')
end

spec.describe('table_cell_builder', function()
  spec.before_each(function()
    stub.replace(image_service, 'is_available', function() return false end)
  end)

  spec.it(
    'reads a cell without a span as plain text and inline code',
    function()
      expect.deep_equal(
        build_cell('costs $5 or `$x$`', function() return {} end),
        {
          text = 'costs $5 or $x$',
          segments = {
            { text = 'costs $5 or ', is_code = false },
            { text = '$x$', is_code = true },
          },
        },
        'cell'
      )
    end
  )

  spec.it(
    'puts the text of a span where the span stood',
    function()
      expect.deep_equal(build_cell 'a $x$ b', {
        text = 'a x b',
        segments = {
          text_segment 'a ',
          text_segment('x', SPAN_HIGHLIGHT),
          text_segment ' b',
        },
      }, 'cell')
    end
  )

  spec.it('adds no empty piece beside a span at an edge of the cell', function()
    expect.deep_equal(build_cell '$x$ b', {
      text = 'x b',
      segments = { text_segment('x', SPAN_HIGHLIGHT), text_segment ' b' },
    }, 'at the start')
    expect.deep_equal(build_cell 'a $x$', {
      text = 'a x',
      segments = { text_segment 'a ', text_segment('x', SPAN_HIGHLIGHT) },
    }, 'at the end')
    expect.deep_equal(build_cell '$x$', {
      text = 'x',
      segments = { text_segment('x', SPAN_HIGHLIGHT) },
    }, 'alone')
  end)

  spec.it(
    'keeps several spans and the text between them in order',
    function()
      expect.deep_equal(build_cell 'a $x$ b $y$$z$', {
        text = 'a x b yz',
        segments = {
          text_segment 'a ',
          text_segment('x', SPAN_HIGHLIGHT),
          text_segment ' b ',
          text_segment('y', SPAN_HIGHLIGHT),
          text_segment('z', SPAN_HIGHLIGHT),
        },
      }, 'cell')
    end
  )

  spec.it(
    'keeps inline code beside a span as code',
    function()
      expect.deep_equal(build_cell '`k` is $x$', {
        text = 'k is x',
        segments = {
          { text = 'k', is_code = true },
          text_segment ' is ',
          text_segment('x', SPAN_HIGHLIGHT),
        },
      }, 'cell')
    end
  )

  spec.it('keeps every highlight of a span', function()
    local span = build_span('x²', 1, 5)
    span.chunks = { { 'x', 'Base' }, { '²', 'Exponent' } }
    expect.deep_equal(build_cell('$x^2$', function() return { span } end), {
      text = 'x²',
      segments = { text_segment('x', 'Base'), text_segment('²', 'Exponent') },
    }, 'cell')
  end)

  spec.it('cuts a cell with wide characters at the bytes of a span', function()
    local cell_dto = build_cell '漢字 $α$ é'
    expect.deep_equal(cell_dto, {
      text = '漢字 α é',
      segments = {
        text_segment '漢字 ',
        text_segment('α', SPAN_HIGHLIGHT),
        text_segment ' é',
      },
    }, 'cell')
    expect.equal(utf8_text.display_width(cell_dto.text), 8, 'width')
  end)

  spec.it(
    'reads an escaped pipe as a pipe before it looks for spans',
    function()
      ---@type string[]
      local read_texts = {}
      local cell_dto = build_cell([[\|a\| $x$]], function(text)
        read_texts[#read_texts + 1] = text
        return read_dollar_spans(text)
      end)
      expect.deep_equal(read_texts, { '|a| $x$' }, 'text read for spans')
      expect.equal(cell_dto.text, '|a| x', 'cell text')
    end
  )

  spec.it('lets an error from the span reader through', function()
    expect.fails(function()
      build_cell('a $x$', function() error(READER_ERROR) end)
    end, READER_ERROR, 'error')
  end)

  spec.it('asks for no limits and no picture without a span', function()
    local loads = draw_pictures {}
    local limits_count = 0
    build_cell('plain', nil, function()
      limits_count = limits_count + 1
      return LIMITS
    end)
    expect.equal(limits_count, 0, 'limits')
    expect.equal(#loads, 0, 'pictures')
  end)

  spec.it('asks for no limits and no picture when none can be drawn', function()
    local loads = draw_pictures {}
    stub.replace(image_service, 'is_available', function() return false end)
    local limits_count = 0
    local request_count = 0
    local span = build_span('x', 3, 5)
    span.request_picture = function()
      request_count = request_count + 1
      return nil
    end
    build_cell('a $x$', function() return { span } end, function()
      limits_count = limits_count + 1
      return LIMITS
    end)
    expect.equal(limits_count, 0, 'limits')
    expect.equal(request_count, 0, 'picture requests')
    expect.equal(#loads, 0, 'pictures')
  end)

  spec.it('leaves room as wide as the picture where a span stood', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 3, 1) }
    local cell_dto = build_cell 'a $x$ b'
    expect.equal(cell_dto.text, 'a     b', 'text')
    expect.deep_equal(
      cell_dto.segments,
      { text_segment 'a ', text_segment '   ', text_segment ' b' },
      'segments'
    )
    expect.deep_equal(
      cell_dto.inline_pictures,
      { { image_id = FIRST_IMAGE_ID, col_offset = 2 } },
      'pictures'
    )
    expect.is_nil(cell_dto.picture, 'no picture for the whole cell')
  end)

  spec.it('keeps the cell as text beside the cell with pictures', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 3, 1) }
    expect.deep_equal(build_cell('a $x$ b').text_only, {
      text = 'a x b',
      segments = {
        text_segment 'a ',
        text_segment('x', SPAN_HIGHLIGHT),
        text_segment ' b',
      },
    }, 'text only')
  end)

  spec.it('places a picture at the start and at the end of a cell', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 3, 1) }
    local start_dto = build_cell '$x$ b'
    local end_dto = build_cell 'a $x$'
    expect.equal(start_dto.text, '    b', 'text at the start')
    expect.equal(start_dto.inline_pictures[1].col_offset, 0, 'at the start')
    expect.equal(end_dto.text, 'a    ', 'text at the end')
    expect.equal(end_dto.inline_pictures[1].col_offset, 2, 'at the end')
  end)

  spec.it('places each picture after the room of the ones before it', function()
    draw_pictures {
      x = build_art(FIRST_IMAGE_ID, 3, 1),
      y = build_art(SECOND_IMAGE_ID, 5, 1),
    }
    local cell_dto = build_cell 'a $x$ b $y$'
    expect.deep_equal(cell_dto.inline_pictures, {
      { image_id = FIRST_IMAGE_ID, col_offset = 2 },
      { image_id = SECOND_IMAGE_ID, col_offset = 8 },
    }, 'pictures')
    expect.equal(utf8_text.display_width(cell_dto.text), 13, 'width')
  end)

  spec.it('counts wide characters before a picture by their width', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 3, 1) }
    local cell_dto = build_cell '漢字 $x$ é'
    expect.equal(cell_dto.text, '漢字     é', 'text')
    expect.equal(cell_dto.inline_pictures[1].col_offset, 5, 'offset')
    expect.equal(utf8_text.display_width(cell_dto.text), 10, 'width')
  end)

  spec.it('shows a span without a picture as text beside a picture', function()
    draw_pictures { y = build_art(FIRST_IMAGE_ID, 3, 1) }
    local cell_dto = build_cell '$x$ and $y$'
    expect.deep_equal(cell_dto.segments, {
      text_segment('x', SPAN_HIGHLIGHT),
      text_segment ' and ',
      text_segment '   ',
    }, 'segments')
    expect.deep_equal(
      cell_dto.inline_pictures,
      { { image_id = FIRST_IMAGE_ID, col_offset = 6 } },
      'pictures'
    )
  end)

  spec.it('carries no pictures when no span has one', function()
    draw_pictures {}
    expect.deep_equal(build_cell 'a $x$', {
      text = 'a x',
      segments = { text_segment 'a ', text_segment('x', SPAN_HIGHLIGHT) },
    }, 'cell')
  end)

  spec.it('asks for a picture of each span within the column limit', function()
    local loads = draw_pictures {}
    build_cell 'a $x$ b $y$'
    expect.deep_equal(loads, {
      { BUF, picture_source 'x', LIMITS.max_columns },
      { BUF, picture_source 'y', LIMITS.max_columns },
    }, 'loads')
  end)

  spec.it(
    'lets a span alone in its cell be as tall as the row limit',
    function()
      local loads = draw_pictures {}
      build_cell '$x$'
      expect.deep_equal(
        loads,
        { { BUF, picture_source 'x', LIMITS.max_columns, LIMITS.max_rows } },
        'loads'
      )
    end
  )

  spec.it('carries a picture taller than a row as the cell picture', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 5, 3) }
    expect.deep_equal(build_cell '$x$', {
      text = '     ',
      segments = { text_segment '     ' },
      picture = { image_id = FIRST_IMAGE_ID, columns = 5, rows = 3 },
    }, 'cell')
  end)

  spec.it('carries a one-row picture alone in its cell inline', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 5, 1) }
    local cell_dto = build_cell '$x$'
    expect.deep_equal(
      cell_dto.inline_pictures,
      { { image_id = FIRST_IMAGE_ID, col_offset = 0 } },
      'pictures'
    )
    expect.is_nil(cell_dto.picture, 'no picture for the whole cell')
  end)

  spec.it(
    'fits pictures into a column as wide as the cell on screen',
    function()
      draw_pictures { x = build_art(FIRST_IMAGE_ID, 3, 1) }
      local cell_dto = build_cell '漢字 $x$'
      expect.equal(table_cell_builder.fit(cell_dto, 8), cell_dto, 'cell')
    end
  )

  spec.it('gives a column narrower than the pictures the text', function()
    draw_pictures { x = build_art(FIRST_IMAGE_ID, 3, 1) }
    local cell_dto = build_cell '漢字 $x$'
    local fitted_dto = table_cell_builder.fit(cell_dto, 7)
    expect.equal(fitted_dto, cell_dto.text_only, 'cell')
    expect.equal(fitted_dto.text, '漢字 x', 'text')
  end)

  spec.it('leaves a cell without pictures alone in a narrow column', function()
    local cell_dto = build_cell 'a $x$ b'
    expect.equal(table_cell_builder.fit(cell_dto, 1), cell_dto, 'cell')
  end)
end)
