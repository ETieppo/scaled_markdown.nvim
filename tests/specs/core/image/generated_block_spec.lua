local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local generated_block = require 'scaled_markdown.core.image.generated_block'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_service = require 'scaled_markdown.core.image.image_service'
local picture_block = require 'scaled_markdown.core.image.picture_block'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local render_diagnostics =
  require 'scaled_markdown.core.render.render_diagnostics'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type ImageSourceProps
local SOURCE = { path = '/cache/formula.png', reader = 'png', version = '1' }
---@type PictureGeneratorProps
local GENERATOR = {
  name = 'latex',
  version = '1',
  settle_ms = 0,
  run = function() end,
}

---@param edited_rows? table<integer, boolean>
---@return RenderContextProps<ModConfigProps>
local function build_context(edited_rows)
  local buf = buffer_factory.from_lines { '$$', 'x^2', '$$' }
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
---@return GeneratedBlockOutcomeEnum
local function render(context_dto)
  return generated_block.render(context_dto, {
    first_row = 0,
    last_row = 2,
    generator = GENERATOR,
    text = 'x^2',
    resolve_width = function(source) return source.version .. '20' end,
  })
end

---@param source ImageSourceProps|false|nil
---@param message? string
local function answer(source, message)
  stub.replace(
    generated_picture,
    'request',
    function() return source, message end
  )
end

spec.describe('generated_block', function()
  ---@type PictureBlockProps[]
  local drawn_blocks

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    drawn_blocks = {}
    stub.replace(image_service, 'is_available', function() return true end)
    stub.replace(
      picture_block,
      'render',
      ---@param block PictureBlockProps
      function(_, block)
        drawn_blocks[#drawn_blocks + 1] = block
        return true
      end
    )
  end)

  spec.it('draws a picture that is ready', function()
    answer(SOURCE)
    expect.equal(render(build_context()), 'drawn', 'outcome')
    expect.deep_equal(drawn_blocks[1].source, SOURCE, 'source')
    expect.equal(drawn_blocks[1].width, '120', 'width')
    expect.equal(drawn_blocks[1].last_row, 2, 'last row')
    expect.is_nil(drawn_blocks[1].starts_fitted, 'starts at its own size')
    expect.truthy(drawn_blocks[1].is_drawing, 'a drawing, of few colors')
  end)

  spec.it('passes on that a picture starts fitted to its room', function()
    answer(SOURCE)
    generated_block.render(build_context(), {
      first_row = 0,
      last_row = 2,
      generator = GENERATOR,
      text = 'x^2',
      starts_fitted = true,
    })
    expect.truthy(drawn_blocks[1].starts_fitted, 'starts fitted')
  end)

  spec.it('lets a picture with a scale be drawn again larger', function()
    ---@type GeneratedPictureRequestProps[]
    local requests = {}
    stub.replace(generated_picture, 'request', function(request)
      requests[#requests + 1] = request
      return SOURCE
    end)
    local context_dto = build_context()
    generated_block.render(context_dto, {
      first_row = 0,
      last_row = 2,
      generator = GENERATOR,
      text = 'x^2',
      key_parts = { '10' },
      options = { font_size = 10 },
      scale = function(scale)
        return {
          key_parts = { tostring(10 * scale) },
          options = { font_size = 10 * scale },
        }
      end,
    })
    local enlarge = drawn_blocks[1].enlarge --[[@as PictureEnlargeFn]]
    expect.deep_equal(enlarge(7, 4), SOURCE, 'the larger picture')
    local request = requests[#requests]
    expect.equal(request.buf, 7, 'for the buffer that asks')
    expect.equal(request.text, 'x^2', 'same text')
    expect.deep_equal(request.key_parts, { '40' }, 'its own key')
    expect.deep_equal(request.options, { font_size = 40 }, 'options')
  end)

  spec.it('offers no larger picture without a scale', function()
    answer(SOURCE)
    render(build_context())
    expect.is_nil(drawn_blocks[1].enlarge, 'enlarge')
  end)

  spec.it('waits for a picture that is being generated', function()
    answer(nil)
    expect.equal(render(build_context()), 'pending', 'outcome')
    expect.equal(#drawn_blocks, 0, 'drawn')
  end)

  spec.it('waits for a picture that is being converted', function()
    answer(SOURCE)
    stub.replace(picture_block, 'render', function() return false end)
    expect.equal(render(build_context()), 'pending', 'outcome')
  end)

  spec.it('reports a failure as a diagnostic on the first row', function()
    answer(false, 'Undefined control sequence: \\bad')
    local context_dto = build_context()
    render_diagnostics.begin_render(context_dto.buf)
    expect.equal(render(context_dto), 'failed', 'outcome')
    render_diagnostics.commit(context_dto.buf)
    local diagnostics = vim.diagnostic.get(context_dto.buf)
    expect.equal(#diagnostics, 1, 'count')
    expect.equal(diagnostics[1].lnum, 0, 'row')
    expect.equal(
      diagnostics[1].message,
      'Undefined control sequence: \\bad',
      'message'
    )
  end)

  spec.it('generates nothing while the block is edited', function()
    local calls = stub.spy(generated_picture, 'request')
    expect.equal(render(build_context { [1] = true }), 'edited', 'outcome')
    expect.equal(#calls, 0, 'requests')
  end)

  spec.it('generates nothing where pictures cannot be drawn', function()
    stub.replace(image_service, 'is_available', function() return false end)
    local calls = stub.spy(generated_picture, 'request')
    expect.equal(render(build_context()), 'unavailable', 'outcome')
    expect.equal(#calls, 0, 'requests')
  end)
end)
