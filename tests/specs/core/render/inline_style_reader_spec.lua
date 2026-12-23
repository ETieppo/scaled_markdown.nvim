local expect = require 'harness.assertions'
local inline_style_reader =
  require 'scaled_markdown.core.render.inline_style_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local FAKE_MOD_NAME = 'fake_style_mod'
local DISABLED_MOD_NAME = 'heading'
local TEXT = 'some text'

---@param highlight string
---@return InlineStyleProps
local function style(highlight)
  return { start_index = 1, end_index = 4, highlight = highlight }
end

---@param read_inline_styles? fun(text: string, context_dto: RenderContextDto<ModConfigProps>): InlineStyleProps[]
---@param name? string
---@return RegisteredModProps
local function fake_mod(read_inline_styles, name)
  return {
    props = {
      name = name or FAKE_MOD_NAME,
      language = 'markdown',
      query = '',
      default_config = {},
      render = function() end,
      read_inline_styles = read_inline_styles,
    },
    query = vim.treesitter.query.parse('markdown', ''),
  }
end

---@param registered_mods RegisteredModProps[]
---@return InlineStyleProps[]
local function read(registered_mods)
  return inline_style_reader.new(
    registered_mods,
    function(mod_config) return { mod_config = mod_config } end
  )(TEXT)
end

spec.describe('inline_style_reader', function()
  spec.before_each(function() plugin_session.start() end)

  spec.it('keeps overlapping styles in the order of the mods', function()
    expect.deep_equal(
      read {
        fake_mod(function() return { style 'First' } end),
        fake_mod(),
        fake_mod(function(text, context_dto)
          expect.equal(text, TEXT, 'text')
          expect.truthy(context_dto.mod_config.enabled, 'its own config')
          return { style 'Second' }
        end),
      },
      { style 'First', style 'Second' },
      'styles'
    )
  end)

  spec.it('skips a mod that is turned off or raises an error', function()
    plugin_session.start { mods = { [DISABLED_MOD_NAME] = { enabled = false } } }
    expect.deep_equal(
      read {
        fake_mod(function() return { style 'Off' } end, DISABLED_MOD_NAME),
        fake_mod(function() error 'broken style reader' end),
        fake_mod(function() return { style 'Kept' } end),
      },
      { style 'Kept' },
      'styles'
    )
  end)
end)
