local diagram_languages =
  require 'scaled_markdown.mods.code_block.diagram_languages'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local expect = require 'harness.assertions'
local mermaid_generator =
  require 'scaled_markdown.mods.code_block.mermaid_generator'
local spec = require 'harness.spec'

local MISSING_COMMAND = 'scaled-markdown-missing-mmdc'

spec.describe('diagram_languages', function()
  spec.before_each(function() executable_lookup.clear_cache() end)

  spec.it('draws a mermaid fence when its command exists', function()
    ---@type CodeBlockDiagramProps
    local diagram = { command = vim.v.progpath }
    local request = diagram_languages.request('mermaid', diagram)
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
    expect.truthy(diagram_languages.request('Mermaid', diagram), 'any case')
  end)

  spec.it('draws nothing for other languages', function()
    ---@type CodeBlockDiagramProps
    local diagram = { command = vim.v.progpath }
    expect.is_nil(diagram_languages.request('lua', diagram), 'lua')
    expect.is_nil(diagram_languages.request(nil, diagram), 'no language')
  end)

  spec.it('draws nothing without diagram settings', function()
    expect.is_nil(diagram_languages.request 'mermaid', 'no settings')
    expect.is_nil(diagram_languages.request('mermaid', {}), 'no command')
  end)

  spec.it(
    'draws nothing when mermaid is turned off',
    function()
      expect.is_nil(
        diagram_languages.request(
          'mermaid',
          { command = vim.v.progpath, enabled = false }
        ),
        'off'
      )
    end
  )

  spec.it(
    'draws nothing when the command is missing',
    function()
      expect.is_nil(
        diagram_languages.request('mermaid', { command = MISSING_COMMAND }),
        'missing'
      )
    end
  )

  spec.it('looks for the command again after a clear', function()
    local command = vim.fn.tempname()
    vim.fn.writefile({ '#!/bin/sh' }, command)
    ---@type CodeBlockDiagramProps
    local diagram = { command = command }
    expect.is_nil(
      diagram_languages.request('mermaid', diagram),
      'not executable'
    )
    vim.uv.fs_chmod(command, tonumber('755', 8))
    expect.is_nil(diagram_languages.request('mermaid', diagram), 'remembered')
    executable_lookup.clear_cache()
    expect.truthy(
      diagram_languages.request('mermaid', diagram),
      'found after a clear'
    )
  end)

  spec.it(
    'names the languages it can draw',
    function()
      expect.deep_equal(diagram_languages.names(), { 'mermaid' }, 'names')
    end
  )
end)
