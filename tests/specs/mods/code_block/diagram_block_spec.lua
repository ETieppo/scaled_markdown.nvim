local buffer_factory = require 'helpers.buffer_factory'
local diagram_block = require 'scaled_markdown.mods.code_block.diagram_block'
local diagram_languages =
  require 'scaled_markdown.mods.code_block.diagram_languages'
local expect = require 'harness.assertions'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local generated_block = require 'scaled_markdown.core.image.generated_block'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type DiagramRequestProps
local REQUEST = {
  generator = {
    name = 'fake',
    version = '1',
    settle_ms = 0,
    run = function() end,
  },
  key_parts = { 'colors', '2' },
  options = { scale = 2 },
  resolve_width = function() return '10' end,
}

---@return RenderContextDto<ModConfigProps>
local function build_context()
  local buf =
    buffer_factory.from_lines { '```mermaid', 'graph TD', '  A', '```' }
  local writer = extmark_writer.new(
    buf,
    render_pipeline.namespace_id(),
    {},
    0,
    nil,
    {}
  )
  local context_dto =
    render_context_builder.build(buf, vim.api.nvim_get_current_win(), writer)
  context_dto.mod_config = {}
  return context_dto
end

---@param language string
---@param read_text fun(): string
---@return FencedBlockDto
local function fenced_block(language, read_text)
  return {
    language = language,
    first_row = 0,
    last_row = 3,
    first_content_row = 1,
    last_content_row = 2,
    prefix = '> ',
    content_col = function() return 2 end,
    read_text = read_text,
  }
end

spec.describe('diagram_block', function()
  spec.before_each(
    function() plugin_session.start { renderer = 'plain', enabled = false } end
  )

  spec.it('hands the block to the generated picture code', function()
    stub.replace(diagram_languages, 'request', function() return REQUEST end)
    local calls = {}
    stub.replace(
      generated_block,
      'render',
      ---@param block GeneratedBlockProps
      function(_, block)
        calls[#calls + 1] = block
        return 'drawn'
      end
    )
    local outcome = diagram_block.render(
      build_context(),
      fenced_block('mermaid', function() return 'graph TD\n  A' end)
    )
    expect.equal(outcome, 'drawn', 'outcome')
    expect.equal(#calls, 1, 'calls')
    expect.equal(calls[1].first_row, 0, 'first row')
    expect.equal(calls[1].last_row, 3, 'last row')
    expect.equal(calls[1].anchor_first_row, 1, 'first row of the source')
    expect.equal(calls[1].anchor_last_row, 2, 'last row of the source')
    expect.equal(calls[1].prefix, '> ', 'what comes before the fence')
    expect.equal(calls[1].text, 'graph TD\n  A', 'text')
    expect.equal(calls[1].generator, REQUEST.generator, 'generator')
    expect.deep_equal(calls[1].key_parts, REQUEST.key_parts, 'key parts')
    expect.deep_equal(calls[1].options, REQUEST.options, 'options')
    expect.equal(calls[1].resolve_width, REQUEST.resolve_width, 'width')
    expect.truthy(calls[1].starts_fitted, 'starts fitted to its room')
  end)

  spec.it('draws nothing for a language without a generator', function()
    stub.replace(diagram_languages, 'request', function() return nil end)
    local calls = stub.spy(generated_block, 'render')
    expect.is_nil(
      diagram_block.render(
        build_context(),
        fenced_block(
          'lua',
          function() error 'read the text of a block that is not drawn' end
        )
      ),
      'outcome'
    )
    expect.equal(#calls, 0, 'calls')
  end)
end)
