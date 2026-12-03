local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'heading'
local PLAIN = RENDERER_ENUM.PLAIN
local TYPEFACE = RENDERER_ENUM.TYPEFACE
local GRAPHICS = RENDERER_ENUM.GRAPHICS
local TOILET = RENDERER_ENUM.TOILET

---@param heading_config table<string, any>
---@return HeadingConfigProps
local function start(heading_config)
  plugin_session.start { renderer = 'plain', mods = { heading = heading_config } }
  return plugin_session.mod_config(MOD_NAME) --[[@as HeadingConfigProps]]
end

spec.describe('heading config', function()
  spec.it('keeps the default icons on plain only', function()
    local config = start {}
    expect.equal(config.h1[PLAIN].icon, '󰉫', 'plain icon')
    expect.is_nil(config.h1[TYPEFACE].icon, 'no scaled icon')
    expect.equal(config.h1[TYPEFACE].rows, 7, 'default size')
  end)

  spec.it('applies a global key to every level and renderer', function()
    local config = start { icon = 'X' }
    for level = 1, 6 do
      local level_config = config['h' .. level]
      expect.equal(level_config[PLAIN].icon, 'X', 'plain icon h' .. level)
      expect.equal(level_config[GRAPHICS].icon, 'X', 'graphics icon h' .. level)
    end
  end)

  spec.it('keeps the global key when a level only sets another', function()
    local config = start { icon = 'X', h6 = { [TYPEFACE] = { rows = 3 } } }
    expect.equal(config.h6[TYPEFACE].icon, 'X', 'global icon')
    expect.equal(config.h6[TYPEFACE].rows, 3, 'own size')
  end)

  spec.it('lets a level beat a global renderer table', function()
    local config = start {
      [PLAIN] = { colors = { '#ffffff', '#ff0000' } },
      h1 = { colors = '#ffff00' },
    }
    expect.equal(config.h1[PLAIN].colors, '#ffff00', 'level colors')
    expect.deep_equal(
      config.h4[PLAIN].colors,
      { '#ffffff', '#ff0000' },
      'global plain colors'
    )
  end)

  spec.it('accepts every key at every level', function()
    local config = start {
      h2 = { [PLAIN] = { style = 'muted', pill_caps = { left = '<' } } },
      h3 = { enabled = false },
    }
    expect.equal(config.h2[PLAIN].style, 'muted', 'plain style')
    expect.equal(config.h2[PLAIN].pill_caps.left, '<', 'plain caps')
    expect.equal(config.h2[PLAIN].pill_caps.right, '', 'cap default kept')
    expect.equal(config.h3[TYPEFACE].enabled, false, 'level disables all')
  end)

  spec.describe('legacy keys', function()
    spec.it('maps icons and line styles by level', function()
      local config = start {
        icons_by_level = { 'A', 'B' },
        line_styles_by_level = { 'muted' },
      }
      expect.equal(config.h1[PLAIN].icon, 'A', 'h1 icon')
      expect.equal(config.h2[PLAIN].icon, 'B', 'h2 icon')
      expect.equal(config.h3[PLAIN].icon, '󰉭', 'h3 default icon')
      expect.equal(config.h1[PLAIN].style, 'muted', 'h1 style')
      expect.is_nil(config.icons_by_level, 'legacy key removed')
      expect.is_nil(config.line_styles_by_level, 'legacy key removed')
    end)

    spec.it('maps renderer styles by level', function()
      local config = start {
        styles = {
          [TYPEFACE] = {
            font = 'Mono',
            symbols = 'block',
            rows_by_level = { 3 },
          },
          [GRAPHICS] = { line_height_cells_by_level = { 1 } },
          [TOILET] = { fonts_by_level = { 'future' } },
        },
      }
      expect.equal(config.h1[TYPEFACE].rows, 3, 'h1 rows')
      expect.equal(config.h2[TYPEFACE].rows, 5, 'h2 default rows')
      expect.equal(config.h4[TYPEFACE].font, 'Mono', 'shared font')
      expect.equal(config.h1[TYPEFACE].symbols, 'block', 'symbols')
      expect.equal(config.h1[GRAPHICS].line_height, 1, 'graphics height')
      expect.equal(config.h1[TOILET].font, 'future', 'toilet font')
      expect.is_nil(config.styles, 'legacy key removed')
    end)

    spec.it('lets new keys win over legacy ones', function()
      local config = start {
        icons_by_level = { 'A' },
        h1 = { [PLAIN] = { icon = 'N' } },
      }
      expect.equal(config.h1[PLAIN].icon, 'N', 'new key')
    end)
  end)
end)
