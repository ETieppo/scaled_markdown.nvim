local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local DEFAULT_CONFIG = require 'scaled_markdown.core.config.default_config'
local config_store = require 'scaled_markdown.core.config.config_store'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

local MOD_NAME = 'sample'
---@type any
local INVALID_RENDERER = 'nope'

---@class SampleModConfigProps: ModConfigProps
---@field items string[]
---@field size integer

---@return table<string, ModConfigProps>
local function build_mod_defaults()
  ---@type SampleModConfigProps
  local sample_defaults = { items = { 'a', 'b', 'c' }, size = 1 }
  return { [MOD_NAME] = sample_defaults }
end

---@param mod_config table<string, any>
---@return ConfigProps
local function build_user_config(mod_config)
  return { mods = { [MOD_NAME] = mod_config } }
end

---@param fields table<string, any>
---@return ConfigProps
local function invalid_config(fields) return fields end

---@return SampleModConfigProps
local function sample_config()
  return config_store.get_mod_config(MOD_NAME) --[[@as SampleModConfigProps]]
end

spec.describe('config_store', function()
  spec.it('starts from the default config when user config is nil', function()
    local config = config_store.setup(nil, {})
    expect.equal(config.renderer, DEFAULT_CONFIG.renderer, 'default renderer')
    expect.deep_equal(
      config.file_types,
      DEFAULT_CONFIG.file_types,
      'file types'
    )
    expect.equal(config_store.get(), config, 'stored config')
  end)

  spec.it('never mutates the default config table', function()
    config_store.setup({ reveal = { cursor_line = false } }, {})
    expect.equal(DEFAULT_CONFIG.reveal.cursor_line, true, 'defaults intact')
  end)

  spec.it('deep merges user values over defaults', function()
    local config = config_store.setup({ reveal = { cursor_line = false } }, {})
    expect.equal(config.reveal.cursor_line, false, 'user value')
    expect.equal(config.reveal.visual_selection, true, 'sibling default kept')
  end)

  spec.it('enables mods by default and merges mod user config', function()
    config_store.setup(build_user_config { size = 2 }, build_mod_defaults())
    local mod_config = sample_config()
    expect.equal(mod_config.enabled, true, 'enabled by default')
    expect.equal(mod_config.size, 2, 'user value')
    expect.deep_equal(mod_config.items, { 'a', 'b', 'c' }, 'default list kept')
  end)

  spec.it('replaces lists instead of merging them by index', function()
    config_store.setup(
      build_user_config { items = { 'x' } },
      build_mod_defaults()
    )
    expect.deep_equal(sample_config().items, { 'x' }, 'replaced list')
  end)

  spec.it('lets users disable a mod', function()
    config_store.setup(
      build_user_config { enabled = false },
      build_mod_defaults()
    )
    expect.equal(sample_config().enabled, false, 'disabled')
  end)

  spec.it('returns an enabled config for unknown mods', function()
    config_store.setup(nil, {})
    expect.deep_equal(
      config_store.get_mod_config 'unknown',
      { enabled = true },
      'unknown mod'
    )
  end)

  spec.it('rejects invalid top level values', function()
    expect.fails(
      function()
        config_store.setup(invalid_config { renderer = INVALID_RENDERER }, {})
      end,
      'renderer',
      'invalid renderer'
    )
    expect.fails(
      function() config_store.setup(invalid_config { enabled = 'yes' }, {}) end,
      'enabled',
      'invalid enabled'
    )
    expect.fails(
      function()
        config_store.setup(invalid_config { file_types = 'markdown' }, {})
      end,
      'file_types',
      'invalid file types'
    )
    for _, max_width in ipairs { 0, -5, 1.5, '90' } do
      expect.fails(
        function()
          config_store.setup(invalid_config { max_width = max_width }, {})
        end,
        'max_width',
        'invalid max_width ' .. tostring(max_width)
      )
    end
  end)

  spec.it('rejects a video frame rate that cannot be played', function()
    for _, frame_rate in ipairs { 0, -5, 51, '12' } do
      expect.fails(
        function()
          config_store.setup(
            invalid_config { images = { video_frame_rate = frame_rate } },
            {}
          )
        end,
        'images.video_frame_rate',
        'invalid frame rate ' .. tostring(frame_rate)
      )
    end
  end)

  spec.it('accepts a video frame rate that is not whole', function()
    local config = config_store.setup(
      { images = { video_frame_rate = 23.976 } },
      {}
    )
    expect.equal(config.images.video_frame_rate, 23.976, 'frame rate')
  end)

  spec.it('accepts an unset or positive integer max_width', function()
    expect.is_nil(config_store.setup(nil, {}).max_width, 'unset by default')
    expect.equal(
      config_store.setup({ max_width = 90 }, {}).max_width,
      90,
      'positive integer'
    )
  end)

  spec.it('draws mermaid diagrams with mmdc by default', function()
    local mermaid = config_store.setup(nil, {}).diagrams.mermaid
    expect.equal(mermaid.enabled, true, 'enabled')
    expect.equal(mermaid.command, 'mmdc', 'command')
    expect.is_nil(mermaid.puppeteer_config, 'puppeteer config')
  end)

  spec.it('keeps the diagram defaults the user leaves out', function()
    local mermaid = config_store.setup({
      diagrams = { mermaid = { puppeteer_config = '~/puppeteer.json' } },
    }, {}).diagrams.mermaid
    expect.equal(mermaid.command, 'mmdc', 'command')
    expect.equal(mermaid.puppeteer_config, '~/puppeteer.json', 'puppeteer')
  end)

  spec.it('rejects diagram settings of the wrong type', function()
    ---@type [table<string, any>, string][]
    local cases = {
      { { mermaid = true }, 'diagrams.mermaid' },
      { { mermaid = { enabled = 'yes' } }, 'diagrams.mermaid.enabled' },
      { { mermaid = { command = 1 } }, 'diagrams.mermaid.command' },
      {
        { mermaid = { puppeteer_config = false } },
        'diagrams.mermaid.puppeteer_config',
      },
    }
    for _, case in ipairs(cases) do
      expect.fails(
        function() config_store.setup(invalid_config { diagrams = case[1] }, {}) end,
        vim.pesc(case[2]),
        case[2]
      )
    end
  end)

  spec.it('keeps the previous config when validation fails', function()
    local valid_config = config_store.setup(
      { renderer = RENDERER_ENUM.TOILET },
      {}
    )
    pcall(
      config_store.setup,
      invalid_config { renderer = INVALID_RENDERER },
      {}
    )
    expect.equal(config_store.get(), valid_config, 'previous config kept')
  end)

  spec.it('validates renderer changes', function()
    config_store.setup(nil, {})
    config_store.set_renderer(RENDERER_ENUM.FIGLET)
    expect.equal(config_store.get().renderer, RENDERER_ENUM.FIGLET, 'changed')
    expect.fails(
      function() config_store.set_renderer(INVALID_RENDERER) end,
      'renderer',
      'invalid renderer change'
    )
    expect.truthy(config_store.is_valid_renderer(RENDERER_ENUM.PLAIN), 'valid')
    expect.falsy(config_store.is_valid_renderer(INVALID_RENDERER), 'invalid')
  end)
end)
