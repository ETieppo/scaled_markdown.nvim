local expect = require 'harness.assertions'
local fenced_block_renderer =
  require 'scaled_markdown.core.render.fenced_block_renderer'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local FAKE_MOD_NAME = 'fake_fence_mod'
local DISABLED_MOD_NAME = 'heading'
---@type FencedBlockProps
local FENCED_BLOCK = {
  language = 'math',
  first_row = 0,
  last_row = 2,
  first_content_row = 1,
  last_content_row = 1,
  prefix = '',
  content_col = function() return 0 end,
  read_text = function() return 'x^2' end,
}

---@param render_fenced_block? fun(fenced_block_dto: FencedBlockProps, context_dto: RenderContextProps<ModConfigProps>): boolean
---@param name? string
---@return RegisteredModProps
local function fake_mod(render_fenced_block, name)
  return {
    props = {
      name = name or FAKE_MOD_NAME,
      language = 'markdown',
      query = '',
      default_config = {},
      render = function() end,
      render_fenced_block = render_fenced_block,
    },
    query = vim.treesitter.query.parse('markdown', ''),
  }
end

---@param registered_mods RegisteredModProps[]
---@return fun(fenced_block_dto: FencedBlockProps): boolean
local function build_renderer(registered_mods)
  return fenced_block_renderer.new(
    registered_mods,
    function(mod_config) return { mod_config = mod_config } end
  )
end

spec.describe('fenced_block_renderer', function()
  spec.before_each(function() plugin_session.start() end)

  spec.it('stops at the first mod that draws the block', function()
    ---@type string[]
    local asked = {}
    local render = build_renderer {
      fake_mod(),
      fake_mod(function()
        asked[#asked + 1] = 'declines'
        return false
      end),
      fake_mod(function(fenced_block_dto, context_dto)
        asked[#asked + 1] = fenced_block_dto.language
        expect.truthy(context_dto.mod_config.enabled, 'its own config')
        return true
      end),
      fake_mod(function()
        asked[#asked + 1] = 'too late'
        return true
      end),
    }
    expect.truthy(render(FENCED_BLOCK), 'drawn')
    expect.deep_equal(asked, { 'declines', 'math' }, 'mods asked')
  end)

  spec.it('draws nothing when no mod takes the block', function()
    local render = build_renderer {
      fake_mod(),
      fake_mod(function() return false end),
    }
    expect.falsy(render(FENCED_BLOCK), 'drawn')
  end)

  spec.it('skips a mod that is turned off', function()
    plugin_session.start { mods = { [DISABLED_MOD_NAME] = { enabled = false } } }
    local render = build_renderer {
      fake_mod(function() return true end, DISABLED_MOD_NAME),
    }
    expect.falsy(render(FENCED_BLOCK), 'drawn')
  end)

  spec.it('ignores a mod that raises an error', function()
    local render = build_renderer {
      fake_mod(function() error 'broken fence renderer' end),
    }
    expect.falsy(render(FENCED_BLOCK), 'drawn')
  end)
end)
