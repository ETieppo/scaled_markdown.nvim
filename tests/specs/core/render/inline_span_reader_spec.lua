local expect = require 'harness.assertions'
local inline_span_reader =
  require 'scaled_markdown.core.render.inline_span_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local FAKE_MOD_NAME = 'fake_span_mod'
local DISABLED_MOD_NAME = 'heading'
local TEXT = 'mass is $m$'

---@param text string
---@return InlineSpanProps
local function span(text)
  return {
    start_index = 9,
    end_index = 11,
    text = text,
    chunks = { { text, 'Normal' } },
    request_picture = function() return nil end,
  }
end

---@param read_inline_spans? fun(text: string, context_dto: RenderContextProps<ModConfigProps>): InlineSpanProps[]
---@param name? string
---@return RegisteredModProps
local function fake_mod(read_inline_spans, name)
  return {
    props = {
      name = name or FAKE_MOD_NAME,
      language = 'markdown',
      query = '',
      default_config = {},
      render = function() end,
      read_inline_spans = read_inline_spans,
    },
    query = vim.treesitter.query.parse('markdown', ''),
  }
end

---@param registered_mods RegisteredModProps[]
---@return fun(text: string): InlineSpanProps[]
local function build_reader(registered_mods)
  return inline_span_reader.new(
    registered_mods,
    function(mod_config) return { mod_config = mod_config } end
  )
end

spec.describe('inline_span_reader', function()
  spec.before_each(function() plugin_session.start() end)

  spec.it('returns the spans of the first mod that finds any', function()
    ---@type string[]
    local texts = {}
    local read = build_reader {
      fake_mod(),
      fake_mod(function() return {} end),
      fake_mod(function(text, context_dto)
        texts[#texts + 1] = text
        expect.truthy(context_dto.mod_config.enabled, 'its own config')
        return { span 'first' }
      end),
      fake_mod(function() return { span 'second' } end),
    }
    local spans = read(TEXT)
    expect.equal(#spans, 1, 'spans')
    expect.equal(spans[1].text, 'first', 'span')
    expect.deep_equal(texts, { TEXT }, 'text read')
  end)

  spec.it('finds no span when no mod reads the text', function()
    local read = build_reader { fake_mod(), fake_mod(function() return {} end) }
    expect.deep_equal(read(TEXT), {}, 'spans')
  end)

  spec.it('skips a mod that is turned off', function()
    plugin_session.start { mods = { [DISABLED_MOD_NAME] = { enabled = false } } }
    local read = build_reader {
      fake_mod(function() return { span 'off' } end, DISABLED_MOD_NAME),
    }
    expect.deep_equal(read(TEXT), {}, 'spans')
  end)

  spec.it('ignores a mod that raises an error', function()
    local read = build_reader {
      fake_mod(function() error 'broken span reader' end),
    }
    expect.deep_equal(read(TEXT), {}, 'spans')
  end)
end)
