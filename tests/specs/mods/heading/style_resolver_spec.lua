local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local expect = require 'harness.assertions'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local level_config = require 'scaled_markdown.mods.heading.level_config'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local style_resolver = require 'scaled_markdown.mods.heading.style_resolver'

local UNSCALED_LEVEL = 4
---@type string[]
local METALLIC_COLORS =
  { '#6e4a0e', '#b8862b', '#f6dc8a', '#fff6d0', '#d4a13c' }

---@return HeadProps
local function build_head()
  return {
    [RENDERER_ENUM.GRAPHICS] = { font = 'Sans:bold', line_height = 3 },
    [RENDERER_ENUM.TYPEFACE] = {
      font = 'Sans:bold',
      symbols = 'block',
      rows = 7,
    },
    [RENDERER_ENUM.TOILET] = { font = 'mono12' },
    [RENDERER_ENUM.FIGLET] = { font = 'big' },
  }
end

spec.describe('style_resolver', function()
  spec.before_each(function() plugin_session.start() end)

  spec.it('resolves a style per renderer', function()
    local styles = style_resolver.resolve(build_head())
    expect.deep_equal(
      styles[RENDERER_ENUM.TYPEFACE],
      { font = 'Sans:bold', symbols = 'block', rows = 7 },
      'typeface'
    )
    expect.deep_equal(
      styles[RENDERER_ENUM.TOILET],
      { font = 'mono12' },
      'toilet'
    )
    expect.deep_equal(styles[RENDERER_ENUM.FIGLET], { font = 'big' }, 'figlet')
    expect.deep_equal(styles[RENDERER_ENUM.GRAPHICS], {
      font = 'Sans:bold',
      line_height_cells = 3,
      gradient_colors = gradient_palette.colors(),
    }, 'graphics')
  end)

  spec.it('picks font drawn symbols in macOS Terminal by default', function()
    local saved_term_program = vim.env.TERM_PROGRAM
    local head = build_head()
    head[RENDERER_ENUM.TYPEFACE].symbols = nil
    vim.env.TERM_PROGRAM = 'Apple_Terminal'
    local apple_symbols =
      style_resolver.resolve(head)[RENDERER_ENUM.TYPEFACE].symbols
    vim.env.TERM_PROGRAM = 'foot'
    local foot_symbols =
      style_resolver.resolve(head)[RENDERER_ENUM.TYPEFACE].symbols
    vim.env.TERM_PROGRAM = saved_term_program
    expect.equal(apple_symbols, 'solid+half+quad+eighth', 'apple terminal')
    expect.equal(foot_symbols, 'octant+solid+half+quad+eighth', 'foot')
  end)

  spec.it('resolves no style for levels without a size', function()
    local mod_config = plugin_session.mod_config 'heading' --[[@as HeadingConfigProps]]
    expect.deep_equal(
      style_resolver.resolve(level_config.resolve(mod_config, UNSCALED_LEVEL)),
      {},
      'no styles'
    )
  end)

  spec.it('skips renderers missing from the props', function()
    local styles = style_resolver.resolve {
      [RENDERER_ENUM.TOILET] = build_head()[RENDERER_ENUM.TOILET],
    }
    expect.deep_equal(vim.tbl_keys(styles), { RENDERER_ENUM.TOILET }, 'toilet')
  end)

  spec.it('skips disabled renderers', function()
    local head = build_head()
    head[RENDERER_ENUM.TOILET].enabled = false
    expect.is_nil(
      style_resolver.resolve(head)[RENDERER_ENUM.TOILET],
      'toilet disabled'
    )
  end)

  spec.it('passes every gradient stop to the graphics style', function()
    plugin_session.start { gradient = { colors = METALLIC_COLORS } }
    expect.deep_equal(
      style_resolver.resolve(build_head())[RENDERER_ENUM.GRAPHICS].gradient_colors,
      METALLIC_COLORS,
      'all stops'
    )
  end)

  spec.it('passes the graphics colors to the graphics style', function()
    local head = build_head()
    head[RENDERER_ENUM.GRAPHICS].colors = '#ff0000'
    expect.deep_equal(
      style_resolver.resolve(head)[RENDERER_ENUM.GRAPHICS].gradient_colors,
      { '#ff0000' },
      'own colors'
    )
  end)

  spec.it(
    'produces scalars or scalar lists so cache keys stay stable',
    function()
      for _, style in pairs(style_resolver.resolve(build_head())) do
        for field_name, value in pairs(style) do
          if type(value) == 'table' then
            for _, item in ipairs(value) do
              expect.not_equal(
                type(item),
                'table',
                field_name .. ' item is scalar'
              )
            end
          end
        end
      end
    end
  )
end)
