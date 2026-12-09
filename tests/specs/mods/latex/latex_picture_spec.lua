local buffer_factory = require 'helpers.buffer_factory'
local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local generated_block = require 'scaled_markdown.core.image.generated_block'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local image_service = require 'scaled_markdown.core.image.image_service'
local latex_picture = require 'scaled_markdown.mods.latex.latex_picture'
local picture_block = require 'scaled_markdown.core.image.picture_block'
local plugin_session = require 'helpers.plugin_session'
local png_size = require 'scaled_markdown.core.image.png_size'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local render_diagnostics =
  require 'scaled_markdown.core.render.render_diagnostics'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local MOD_NAME = 'latex'
local MISSING_COMMAND = 'scaled-markdown-missing-ratex'
local RATEX_VARIABLE = 'SCALED_MARKDOWN_RATEX'
local REAL_WAIT_MS = 5000
local CELL_HEIGHT = 25
---@type string[]
local DISPLAY_LINES = { '$$', [[x^2 % squared]], [[+ 1]], '$$' }

---@param lines string[]
---@param is_display? boolean
---@return LatexBlockProps
local function build_block(lines, is_display)
  ---@type LatexRowSliceProps[]
  local row_slices = {}
  for index, line in ipairs(lines) do
    row_slices[index] = { row = index - 1, start_col = 0, end_col = #line }
  end
  local joined = table.concat(lines, '\n')
  local delimiter_width = is_display == false and 1 or 2
  return {
    is_display = is_display ~= false,
    is_standalone = true,
    source = joined:sub(delimiter_width + 1, #joined - delimiter_width),
    row_slices = row_slices,
    anchor_row = 1,
    anchor_col = 0,
  }
end

---@param lines string[]
---@param mod_config? table<string, any>
---@return RenderContextProps<LatexConfigProps>
local function build_context(lines, mod_config)
  plugin_session.start_with_only(
    MOD_NAME,
    vim.tbl_extend('force', { command = vim.v.progpath }, mod_config or {})
  )
  local buf = buffer_factory.from_lines(lines)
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
  context_dto.mod_config = plugin_session.mod_config(MOD_NAME)
  return context_dto --[[@as RenderContextProps<LatexConfigProps>]]
end

---@return GeneratedBlockProps[]
local function capture_blocks()
  ---@type GeneratedBlockProps[]
  local blocks = {}
  stub.replace(
    generated_block,
    'render',
    ---@param block GeneratedBlockProps
    function(_, block)
      blocks[#blocks + 1] = block
      return 'pending'
    end
  )
  return blocks
end

spec.describe('latex_picture', function()
  spec.before_each(function()
    stub.replace(
      terminal_cell_size,
      'resolve',
      function() return { width = 10, height = CELL_HEIGHT } end
    )
  end)

  spec.it('asks for a picture of the whole block', function()
    local blocks = capture_blocks()
    local context_dto = build_context(DISPLAY_LINES)
    expect.equal(
      latex_picture.render(build_block(DISPLAY_LINES), context_dto),
      'pending',
      'outcome'
    )
    local block = blocks[1]
    expect.equal(block.first_row, 0, 'first row')
    expect.equal(block.last_row, 3, 'last row')
    expect.equal(block.text, 'x^2 + 1', 'formula on one line')
    expect.equal(block.generator.name, 'ratex', 'generator')
    expect.is_nil(block.resolve_width, 'natural width')
    expect.equal(block.is_centered, false, 'not centered')
    local options = block.options --[[@as RatexJobOptionsProps]]
    expect.equal(options.font_size, 20, 'font size from the cell height')
    expect.equal(options.is_inline, false, 'display style')
    expect.matches(options.color, '^#%x%x%x%x%x%x$', 'color')
    expect.matches(
      options.colored_text or '',
      [[\textcolor]],
      'colored formula'
    )
    expect.deep_equal(block.key_parts, {
      '20',
      options.color,
      'display',
      options.colored_text,
    }, 'key parts')
  end)

  spec.it('centers the picture when display math is centered', function()
    local blocks = capture_blocks()
    latex_picture.render(
      build_block(DISPLAY_LINES),
      build_context(DISPLAY_LINES, { center_display_math = true })
    )
    expect.equal(blocks[1].is_centered, true, 'centered')
  end)

  spec.it('draws a formula alone on its line in inline style', function()
    local blocks = capture_blocks()
    local lines = { '$x^2$' }
    latex_picture.render(build_block(lines, false), build_context(lines))
    expect.equal(blocks[1].options.is_inline, true, 'inline style')
    expect.equal(blocks[1].key_parts[3], 'inline', 'style key')
  end)

  spec.it('leaves the colors out when symbol highlighting is off', function()
    local blocks = capture_blocks()
    latex_picture.render(
      build_block(DISPLAY_LINES),
      build_context(DISPLAY_LINES, { highlight_symbols = false })
    )
    expect.is_nil(blocks[1].options.colored_text, 'colored formula')
    expect.equal(blocks[1].key_parts[4], '', 'color key')
  end)

  spec.it('asks for nothing when pictures are not wanted', function()
    local blocks = capture_blocks()
    expect.is_nil(
      latex_picture.render(
        build_block(DISPLAY_LINES),
        build_context(DISPLAY_LINES, { renderer = 'text' })
      ),
      'text renderer'
    )
    expect.is_nil(
      latex_picture.render(
        build_block(DISPLAY_LINES),
        build_context(DISPLAY_LINES, { command = MISSING_COMMAND })
      ),
      'missing command'
    )
    local empty_lines = { '$$', '% nothing', '$$' }
    expect.is_nil(
      latex_picture.render(build_block(empty_lines), build_context(empty_lines)),
      'empty formula'
    )
    expect.equal(#blocks, 0, 'requests')
  end)

  spec.it('draws formulas with the real command', function()
    local command = vim.env[RATEX_VARIABLE] or ''
    spec.skip_unless(
      command ~= '' and environment.has_executable(command),
      ('needs RaTeX: set %s to its render binary'):format(RATEX_VARIABLE)
    )
    generated_cache_folder.install()
    stub.replace(image_service, 'is_available', function() return true end)
    ---@type PictureBlockProps[]
    local drawn_blocks = {}
    stub.replace(
      picture_block,
      'render',
      ---@param block PictureBlockProps
      function(_, block)
        drawn_blocks[#drawn_blocks + 1] = block
        return true
      end
    )
    local lines = {
      '$$',
      [[\int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}]],
      '$$',
    }
    local context_dto = build_context(lines, { command = command })
    local block = build_block(lines)
    expect.truthy(
      vim.wait(
        REAL_WAIT_MS,
        function() return latex_picture.render(block, context_dto) == 'drawn' end,
        20
      ),
      'drawn'
    )
    local width, height = png_size.read(drawn_blocks[1].source.path)
    expect.at_least(width or 0, 100, 'width')
    expect.equal(height, 48, 'height at a 20 px font')
    local bad_lines = { '$$', [[\badcommand{x}]], '$$' }
    local bad_context = build_context(bad_lines, { command = command })
    render_diagnostics.begin_render(bad_context.buf)
    expect.truthy(
      vim.wait(
        REAL_WAIT_MS,
        function()
          return latex_picture.render(build_block(bad_lines), bad_context)
            == 'failed'
        end,
        20
      ),
      'failed'
    )
    render_diagnostics.commit(bad_context.buf)
    expect.matches(
      vim.diagnostic.get(bad_context.buf)[1].message,
      'Undefined control sequence: \\badcommand',
      'diagnostic'
    )
  end)
end)
