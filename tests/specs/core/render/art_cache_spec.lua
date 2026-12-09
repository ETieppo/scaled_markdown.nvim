local art_cache = require 'scaled_markdown.core.render.art_cache'
local command_lookup = require 'scaled_markdown.core.text_art.command_lookup'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

spec.describe('art_cache', function()
  spec.it('looks for commands again after a clear', function()
    local calls = stub.spy(command_lookup, 'clear')
    art_cache.clear()
    expect.equal(#calls, 1, 'cleared')
  end)
end)
