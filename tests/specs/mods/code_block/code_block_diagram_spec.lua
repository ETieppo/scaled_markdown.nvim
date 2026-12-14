local diagram_languages =
  require 'scaled_markdown.mods.code_block.diagram_languages'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_pictures = require 'helpers.fake_pictures'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local generated_block = require 'scaled_markdown.core.image.generated_block'
local mermaid_generator =
  require 'scaled_markdown.mods.code_block.mermaid_generator'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local MOD_NAME = 'code_block'
---@type string[]
local MERMAID_LINES = { '```mermaid', 'flowchart LR', '  A --> B', '```' }

---@param mermaid? CodeBlockDiagramProps
local function start(mermaid)
  plugin_session.start_with_only(MOD_NAME, {}, {
    diagrams = {
      mermaid = vim.tbl_extend(
        'force',
        { command = vim.v.progpath },
        mermaid or {}
      ),
    },
  })
  executable_lookup.clear_cache()
end

---@param outcome GeneratedBlockOutcomeEnum
---@return GeneratedBlockProps[]
local function answer(outcome)
  ---@type GeneratedBlockProps[]
  local blocks = {}
  stub.replace(
    generated_block,
    'render',
    ---@param block GeneratedBlockProps
    function(_, block)
      blocks[#blocks + 1] = block
      return outcome
    end
  )
  return blocks
end

---@param buf integer
---@return boolean
local function has_box(buf)
  return extmark_reader.find(buf, extmark_predicates.virt_lines_above) ~= nil
end

spec.describe('code_block_diagram', function()
  spec.it('draws a closed mermaid fence as its diagram', function()
    start()
    local blocks = answer 'drawn'
    local buf = plugin_session.render_lines(MERMAID_LINES)
    expect.at_least(#blocks, 1, 'requests')
    expect.equal(blocks[1].first_row, 0, 'opening fence')
    expect.equal(blocks[1].last_row, 3, 'closing fence')
    expect.equal(blocks[1].anchor_first_row, 1, 'first row of the source')
    expect.equal(blocks[1].anchor_last_row, 2, 'last row of the source')
    expect.equal(blocks[1].prefix, '', 'what comes before the fence')
    expect.equal(blocks[1].text, 'flowchart LR\n  A --> B', 'text')
    expect.equal(blocks[1].generator, mermaid_generator.GENERATOR, 'generator')
    expect.falsy(has_box(buf), 'no box')
  end)

  spec.it('keeps the code block until the diagram is drawn', function()
    for _, outcome in ipairs { 'pending', 'failed', 'edited', 'unavailable' } do
      start()
      answer(outcome)
      expect.truthy(
        has_box(plugin_session.render_lines(MERMAID_LINES)),
        outcome
      )
    end
  end)

  spec.it('keeps a fence that is not closed yet a code block', function()
    start()
    local blocks = answer 'drawn'
    local buf =
      plugin_session.render_lines { '```mermaid', 'flowchart LR', '  A' }
    expect.equal(#blocks, 0, 'requests')
    expect.truthy(has_box(buf), 'box')
  end)

  spec.it('keeps a fence with nothing inside a code block', function()
    start()
    local blocks = answer 'drawn'
    plugin_session.render_lines { '```mermaid', '```' }
    expect.equal(#blocks, 0, 'requests')
  end)

  spec.it('leaves other languages alone', function()
    start()
    local blocks = answer 'drawn'
    plugin_session.render_lines { '```lua', 'local a = 1', '```' }
    expect.equal(#blocks, 0, 'requests')
  end)

  spec.it('keeps the code block when mermaid is turned off', function()
    start { enabled = false }
    local blocks = answer 'drawn'
    expect.truthy(has_box(plugin_session.render_lines(MERMAID_LINES)), 'box')
    expect.equal(#blocks, 0, 'requests')
  end)

  spec.it('keeps the code block when mmdc is missing', function()
    start { command = 'scaled-markdown-missing-mmdc' }
    local blocks = answer 'drawn'
    expect.truthy(has_box(plugin_session.render_lines(MERMAID_LINES)), 'box')
    expect.equal(#blocks, 0, 'requests')
  end)

  spec.it('reads a quoted diagram without the quote markers', function()
    start()
    local blocks = answer 'drawn'
    plugin_session.render_lines {
      '> ```mermaid',
      '> flowchart LR',
      '>   A --> B',
      '> ```',
    }
    expect.equal(blocks[1].text, 'flowchart LR\n  A --> B', 'text')
    expect.equal(blocks[1].prefix, '> ', 'what comes before the fence')
  end)

  spec.describe('on screen', function()
    ---@type string[]
    local LINES = { 'before', '```mermaid', 'flowchart LR', '  A --> B', '```' }

    spec.it('gets the room of the code block mod', function()
      plugin_session.start_with_only(MOD_NAME, { max_width = 60 }, {
        max_width = 40,
        diagrams = { mermaid = { command = vim.v.progpath } },
      })
      executable_lookup.clear_cache()
      local requests = fake_pictures.install()
      stub.replace(
        generated_picture,
        'request',
        function() return { path = '/d.png', reader = 'png', version = '1' } end
      )
      plugin_session.render_lines(vim.deepcopy(LINES))
      expect.equal(requests[#requests].max_columns, 60, 'room')
    end)

    spec.it('keeps its rows free of the text that follows', function()
      start()
      local art = fake_pictures.ART
      fake_pictures.install()
      stub.replace(
        generated_picture,
        'request',
        function() return { path = '/d.png', reader = 'png', version = '1' } end
      )
      local buf = plugin_session.render_lines(
        vim.list_extend(vim.deepcopy(LINES), { 'after' })
      )
      vim.treesitter.start(buf, 'markdown')
      vim.wo.conceallevel = 2
      plugin_session.render(buf)
      vim.cmd.redraw()
      local picture_row = vim.fn.screenpos(0, 4, 1).row
      expect.equal(picture_row, 2, 'picture under the first line')
      expect.equal(
        vim.fn.screenpos(0, 6, 1).row,
        picture_row + art.rows,
        'text under the picture'
      )
    end)
  end)
end)
