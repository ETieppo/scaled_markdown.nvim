local command_lookup = require 'scaled_markdown.core.text_art.command_lookup'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

local MISSING_COMMAND = 'scaled-markdown-missing-command'

spec.describe('command_lookup', function()
  spec.before_each(command_lookup.clear)

  spec.it('finds a command that can run', function()
    expect.truthy(command_lookup.is_executable(vim.v.progpath), 'found')
    expect.falsy(command_lookup.is_executable(MISSING_COMMAND), 'missing')
  end)

  spec.it('looks for a command again only after a clear', function()
    local command = vim.fn.tempname()
    vim.fn.writefile({ '#!/bin/sh' }, command)
    expect.falsy(command_lookup.is_executable(command), 'not executable')
    vim.uv.fs_chmod(command, tonumber('755', 8))
    expect.falsy(command_lookup.is_executable(command), 'remembered')
    command_lookup.clear()
    expect.truthy(command_lookup.is_executable(command), 'found after a clear')
  end)
end)
