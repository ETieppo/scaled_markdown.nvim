local config_store = require 'scaled_markdown.core.config.config_store'
local diagram_languages =
  require 'scaled_markdown.mods.code_block.diagram_languages'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local expect = require 'harness.assertions'
local mermaid_generator =
  require 'scaled_markdown.mods.code_block.mermaid_generator'
local spec = require 'harness.spec'

local MISSING_COMMAND = 'scaled-markdown-missing-mmdc'

---@param mermaid CodeBlockDiagramProps
local function configure(mermaid)
  config_store.setup({ diagrams = { mermaid = mermaid } }, {})
  executable_lookup.clear_cache()
end

spec.describe('diagram_languages', function()
  spec.it('draws a mermaid fence when its command exists', function()
    configure { command = vim.v.progpath }
    local request = diagram_languages.request 'mermaid'
    expect.truthy(request, 'request')
    expect.equal(
      (request --[[@as DiagramRequestProps]]).generator,
      mermaid_generator.GENERATOR,
      'generator'
    )
    expect.equal(
      (request --[[@as DiagramRequestProps]]).options.command,
      vim.v.progpath,
      'command'
    )
    expect.truthy(diagram_languages.request 'Mermaid', 'any case')
  end)

  spec.it('draws nothing for other languages', function()
    configure { command = vim.v.progpath }
    expect.is_nil(diagram_languages.request 'lua', 'lua')
    expect.is_nil(diagram_languages.request(nil), 'no language')
  end)

  spec.it('draws nothing when mermaid is turned off', function()
    configure { command = vim.v.progpath, enabled = false }
    expect.is_nil(diagram_languages.request 'mermaid', 'off')
  end)

  spec.it('draws nothing when the command is missing', function()
    configure { command = MISSING_COMMAND }
    expect.is_nil(diagram_languages.request 'mermaid', 'missing')
  end)

  spec.it('looks for the command again after a clear', function()
    local command = vim.fn.tempname()
    vim.fn.writefile({ '#!/bin/sh' }, command)
    configure { command = command }
    expect.is_nil(diagram_languages.request 'mermaid', 'not executable')
    vim.uv.fs_chmod(command, tonumber('755', 8))
    expect.is_nil(diagram_languages.request 'mermaid', 'remembered')
    executable_lookup.clear_cache()
    expect.truthy(diagram_languages.request 'mermaid', 'found after a clear')
  end)

  spec.it(
    'names the languages it can draw',
    function()
      expect.deep_equal(diagram_languages.names(), { 'mermaid' }, 'names')
    end
  )
end)
