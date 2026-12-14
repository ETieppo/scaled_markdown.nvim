local CODE_BLOCK_CONFIG_SCHEMA =
  require 'scaled_markdown.mods.code_block.config_schema'
local DEFAULT_CODE_BLOCK_CONFIG =
  require 'scaled_markdown.mods.code_block.default_config'
local config_store = require 'scaled_markdown.core.config.config_store'
local expect = require 'harness.assertions'
local language_config =
  require 'scaled_markdown.mods.code_block.language_config'
local spec = require 'harness.spec'

local MOD_NAME = 'code_block'
local DEFAULT_COMMAND = 'mmdc'
local PUPPETEER_CONFIG = '~/puppeteer.json'

---@param user_config table<string, any>
---@return CodeBlockConfigProps
local function setup(user_config)
  config_store.setup(
    user_config,
    { [MOD_NAME] = DEFAULT_CODE_BLOCK_CONFIG },
    { [MOD_NAME] = CODE_BLOCK_CONFIG_SCHEMA }
  )
  return config_store.get_mod_config(MOD_NAME) --[[@as CodeBlockConfigProps]]
end

---@param mod_config CodeBlockConfigProps
---@param language string
---@return CodeBlockDiagramProps
local function language_diagram(mod_config, language)
  return language_config.resolve(mod_config, language).diagram --[[@as CodeBlockDiagramProps]]
end

---@param diagram any
---@return table<string, any>
local function code_block_config(diagram)
  return { mods = { [MOD_NAME] = { diagram = diagram } } }
end

spec.describe('diagram_config', function()
  spec.it('draws mermaid diagrams with mmdc by default', function()
    local mermaid = language_diagram(setup {}, 'mermaid')
    expect.equal(mermaid.enabled, true, 'enabled')
    expect.equal(mermaid.command, DEFAULT_COMMAND, 'command')
    expect.is_nil(mermaid.puppeteer_config, 'puppeteer config')
  end)

  spec.it('keeps the diagram defaults the user leaves out', function()
    local mermaid = language_diagram(
      setup(code_block_config { puppeteer_config = PUPPETEER_CONFIG }),
      'mermaid'
    )
    expect.equal(mermaid.command, DEFAULT_COMMAND, 'command')
    expect.equal(mermaid.puppeteer_config, PUPPETEER_CONFIG, 'puppeteer')
  end)

  spec.it('lets a language override the global diagram', function()
    local mod_config = setup {
      mods = {
        [MOD_NAME] = {
          languages = { mermaid = { diagram = { command = 'x' } } },
        },
      },
    }
    expect.equal(language_diagram(mod_config, 'mermaid').command, 'x', 'own')
    expect.equal(
      language_diagram(mod_config, 'lua').command,
      DEFAULT_COMMAND,
      'others keep the global command'
    )
  end)

  spec.it('maps the legacy diagrams key', function()
    local mermaid = language_diagram(
      setup { diagrams = { mermaid = { puppeteer_config = PUPPETEER_CONFIG } } },
      'mermaid'
    )
    expect.equal(mermaid.command, DEFAULT_COMMAND, 'command')
    expect.equal(mermaid.puppeteer_config, PUPPETEER_CONFIG, 'puppeteer')
  end)

  spec.it('prefers the diagram key over the legacy one', function()
    local user_config = code_block_config { command = 'new' }
    user_config.diagrams = { mermaid = { command = 'old' } }
    expect.equal(
      language_diagram(setup(user_config), 'mermaid').command,
      'new',
      'command'
    )
  end)

  spec.it('rejects diagram settings of the wrong type', function()
    ---@type [table<string, any>, string][]
    local cases = {
      { code_block_config(true), 'mods.code_block.diagram' },
      {
        code_block_config { enabled = 'yes' },
        'mods.code_block.diagram.enabled',
      },
      { code_block_config { command = 1 }, 'mods.code_block.diagram.command' },
      {
        code_block_config { puppeteer_config = false },
        'mods.code_block.diagram.puppeteer_config',
      },
      {
        {
          mods = { [MOD_NAME] = { languages = { mermaid = { diagram = 1 } } } },
        },
        'mods.code_block.languages.mermaid.diagram',
      },
      { { diagrams = { mermaid = true } }, 'mods.code_block.diagram' },
    }
    for _, case in ipairs(cases) do
      expect.fails(function() setup(case[1]) end, vim.pesc(case[2]), case[2])
    end
  end)
end)
