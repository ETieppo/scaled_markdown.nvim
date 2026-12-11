local expect = require 'harness.assertions'
local latex_inline_spans =
  require 'scaled_markdown.mods.latex.latex_inline_spans'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'latex'

---@param text string
---@return string[] sources
---@return string[] texts
local function read(text)
  ---@type string[]
  local sources = {}
  ---@type string[]
  local texts = {}
  local spans = latex_inline_spans.read(text, {
    buf = 0,
    mod_config = plugin_session.mod_config(MOD_NAME),
  })
  for index, span in ipairs(spans) do
    sources[index] = text:sub(span.start_index, span.end_index)
    texts[index] = span.text
  end
  return sources, texts
end

spec.describe('latex_inline_spans', function()
  spec.before_each(function() plugin_session.start_with_only(MOD_NAME) end)

  spec.it('finds the formulas of a text', function()
    local sources, texts = read [[a $x^2$ and $\alpha$ b]]
    expect.deep_equal(sources, { '$x^2$', [[$\alpha$]] }, 'sources')
    expect.deep_equal(texts, { 'x²', 'α' }, 'texts')
  end)

  spec.it('reads display math and math in backticks', function()
    local _, texts = read '$$x^2$$ and $`y^2`$'
    expect.deep_equal(texts, { 'x²', 'y²' }, 'texts')
  end)

  spec.it('finds nothing in prices, code or plain text', function()
    for _, text in ipairs { 'plain', '$5 and $10', '`$x$`', 'one $' } do
      expect.deep_equal(read(text), {}, text)
    end
  end)
end)
