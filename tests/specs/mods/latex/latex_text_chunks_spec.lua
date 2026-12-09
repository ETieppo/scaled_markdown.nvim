local expect = require 'harness.assertions'
local latex_text_chunks = require 'scaled_markdown.mods.latex.latex_text_chunks'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'latex'
local MATH_GROUP = 'ScaledMarkdownLatex'
local NUMBER_GROUP = 'ScaledMarkdownLatexNumber'
local RELATION_GROUP = 'ScaledMarkdownLatexRelation'
local TEXT = 'x = 1'
local OVERRIDE_COLOR = '#ff5555'
local OVERRIDE_COLOR_VALUE = 0xff5555
---@type table<string, boolean>
local IS_PLAIN_GROUP = {
  [MATH_GROUP] = true,
  [NUMBER_GROUP] = true,
  [RELATION_GROUP] = true,
}

---@param mod_config? table<string, any>
---@return LatexConfigProps
local function start(mod_config)
  plugin_session.start_with_only(MOD_NAME, mod_config)
  return plugin_session.mod_config(MOD_NAME) --[[@as LatexConfigProps]]
end

---@param chunks [string, string][]
---@return string[]
local function chunk_texts(chunks)
  return vim.tbl_map(
    ---@param chunk [string, string]
    ---@return string
    function(chunk) return chunk[1] end,
    chunks
  )
end

spec.describe('latex_text_chunks', function()
  spec.it(
    'puts the text in one math chunk without symbol highlighting',
    function()
      expect.deep_equal(
        latex_text_chunks.build(0, TEXT, start { highlight_symbols = false }),
        { { TEXT, MATH_GROUP } },
        'chunks'
      )
    end
  )

  spec.it(
    'splits the text into a chunk per symbol class',
    function()
      expect.deep_equal(
        latex_text_chunks.build(0, TEXT, start { highlight_symbols = true }),
        {
          { 'x ', MATH_GROUP },
          { '=', RELATION_GROUP },
          { ' ', MATH_GROUP },
          { '1', NUMBER_GROUP },
        },
        'chunks'
      )
    end
  )

  spec.it('pads the text on the left by the given width', function()
    expect.deep_equal(
      latex_text_chunks.build(3, TEXT, start { highlight_symbols = false }),
      { { '   ', MATH_GROUP }, { TEXT, MATH_GROUP } },
      'one highlight'
    )
    expect.deep_equal(
      latex_text_chunks.build(2, '1', start { highlight_symbols = true }),
      { { '  ', MATH_GROUP }, { '1', NUMBER_GROUP } },
      'symbol highlights'
    )
  end)

  spec.it('adds no padding for a width of zero', function()
    expect.deep_equal(
      chunk_texts(
        latex_text_chunks.build(0, TEXT, start { highlight_symbols = false })
      ),
      { TEXT },
      'one highlight'
    )
    expect.deep_equal(
      chunk_texts(
        latex_text_chunks.build(0, '1', start { highlight_symbols = true })
      ),
      { '1' },
      'symbol highlights'
    )
  end)

  spec.it('draws every chunk in the color the mod config sets', function()
    local chunks = latex_text_chunks.build(
      2,
      TEXT,
      start { highlight_symbols = true, fg = OVERRIDE_COLOR }
    )
    expect.deep_equal(
      chunk_texts(chunks),
      { '  ', 'x ', '=', ' ', '1' },
      'texts'
    )
    for _, chunk in ipairs(chunks) do
      expect.falsy(IS_PLAIN_GROUP[chunk[2]], chunk[1])
      expect.equal(
        vim.api.nvim_get_hl(0, { name = chunk[2], link = false }).fg,
        OVERRIDE_COLOR_VALUE,
        chunk[1]
      )
    end
  end)

  spec.it('draws the single chunk in the color the mod config sets', function()
    local chunks = latex_text_chunks.build(
      0,
      TEXT,
      start { highlight_symbols = false, fg = OVERRIDE_COLOR }
    )
    expect.deep_equal(chunk_texts(chunks), { TEXT }, 'texts')
    expect.equal(
      vim.api.nvim_get_hl(0, { name = chunks[1][2], link = false }).fg,
      OVERRIDE_COLOR_VALUE,
      'color'
    )
  end)
end)
