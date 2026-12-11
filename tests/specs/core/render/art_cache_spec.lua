local art_cache = require 'scaled_markdown.core.render.art_cache'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

spec.describe('art_cache', function()
  spec.it('looks for commands again after a clear', function()
    local calls = stub.spy(executable_lookup, 'clear_cache')
    art_cache.clear()
    expect.equal(#calls, 1, 'cleared')
  end)
end)
