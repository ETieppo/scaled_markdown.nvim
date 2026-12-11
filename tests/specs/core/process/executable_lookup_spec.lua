local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

local MISSING_COMMAND = 'scaled-markdown-missing-command'

spec.describe('executable_lookup', function()
  spec.before_each(executable_lookup.clear_cache)

  spec.it('finds a command that can run', function()
    expect.truthy(executable_lookup.exists_cached(vim.v.progpath), 'found')
    expect.falsy(executable_lookup.exists_cached(MISSING_COMMAND), 'missing')
  end)

  spec.it('looks for a command again only after a clear', function()
    local command = vim.fn.tempname()
    vim.fn.writefile({ '#!/bin/sh' }, command)
    expect.falsy(executable_lookup.exists_cached(command), 'not executable')
    vim.uv.fs_chmod(command, tonumber('755', 8))
    expect.falsy(executable_lookup.exists_cached(command), 'remembered')
    executable_lookup.clear_cache()
    expect.truthy(
      executable_lookup.exists_cached(command),
      'found after a clear'
    )
  end)
end)
