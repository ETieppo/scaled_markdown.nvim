local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local MOD_NAME = 'code_block'
local LUA_ICON = '\u{E620} '
local UNKNOWN_ICON = '\u{F121} '
---@type string[]
local LUA_LINES = { '```lua', 'local a = 1', '```' }
---@type string[]
local UNKNOWN_LINES = { '```mylang', 'x', '```' }

---@param lines string[]
---@param mod_config table<string, any>
---@return string
local function top_border(lines, mod_config)
  local buf = plugin_session.render_only(MOD_NAME, lines, mod_config)
  local entry = extmark_reader.find(buf, extmark_predicates.virt_lines_above)
  if not entry then return '' end
  return vim.trim(extmark_reader.virt_line_string(entry.details.virt_lines[1]))
end

spec.describe('code_block config', function()
  spec.it('keeps the built-in and unknown language icons', function()
    expect.matches(top_border(LUA_LINES, {}), LUA_ICON .. 'lua', 'lua icon')
    expect.matches(
      top_border(UNKNOWN_LINES, {}),
      UNKNOWN_ICON .. 'mylang',
      'unknown'
    )
  end)

  spec.it('applies a global icon to every language', function()
    expect.matches(top_border(LUA_LINES, { icon = '# ' }), '# lua', 'lua')
    expect.matches(
      top_border(UNKNOWN_LINES, { icon = '# ' }),
      '# mylang',
      'mylang'
    )
  end)

  spec.it('lets a language override the global keys', function()
    local mod_config = {
      icon = '# ',
      min_width = 20,
      languages = { mylang = { icon = 'Z ', min_width = 50 } },
    }
    expect.matches(top_border(LUA_LINES, mod_config), '# lua', 'global icon')
    local unknown_border = top_border(UNKNOWN_LINES, mod_config)
    expect.matches(unknown_border, 'Z mylang', 'own icon')
    expect.equal(utf8_text.display_width(unknown_border), 50, 'own width')
  end)

  spec.it('leaves disabled languages untouched', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      LUA_LINES,
      { languages = { lua = { enabled = false } } }
    )
    expect.equal(#extmark_reader.list(buf), 0, 'no extmarks')
  end)

  spec.it('accepts a key or false for the pan keys', function()
    plugin_session.start_with_only(
      MOD_NAME,
      { keys = { pan_left = false, pan_right = 'L' } }
    )
    local resolved = plugin_session.mod_config(MOD_NAME) --[[@as CodeBlockConfigProps]]
    expect.deep_equal(
      resolved.keys,
      { pan_left = false, pan_right = 'L' },
      'resolved'
    )
    local is_valid, message = pcall(
      plugin_session.start_with_only,
      MOD_NAME,
      { keys = { pan_left = 1 } }
    )
    expect.falsy(is_valid, 'a number is not a key')
    expect.matches(
      tostring(message),
      'mods%.code_block.*%.keys%.pan_left',
      'names the option'
    )
  end)

  spec.it('maps the legacy icon keys', function()
    local mod_config = {
      language_icons = { Lua = 'L ' },
      default_language_icon = '? ',
    }
    expect.matches(top_border(LUA_LINES, mod_config), 'L lua', 'legacy lua')
    expect.matches(
      top_border(UNKNOWN_LINES, mod_config),
      '%? mylang',
      'legacy default'
    )
    local resolved = plugin_session.mod_config(MOD_NAME) --[[@as CodeBlockConfigProps]]
    expect.is_nil(resolved.language_icons, 'legacy key removed')
    expect.matches(
      top_border({ '```python', 'pass', '```' }, mod_config),
      '\u{E606} python',
      'other built-in icons kept'
    )
  end)
end)
