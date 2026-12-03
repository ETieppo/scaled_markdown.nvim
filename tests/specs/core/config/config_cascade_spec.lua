local config_cascade = require 'scaled_markdown.core.config.config_cascade'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

---@type ConfigAxisProps
local LEVEL_AXIS = { keys = { 'l1', 'l2' } }
---@type ConfigAxisProps
local KIND_AXIS = { keys = { 'plain', 'fancy' } }

spec.describe('config_cascade', function()
  spec.it('deep merges flat configs without axes', function()
    local resolved = config_cascade.resolve(
      { { size = 1, nested = { a = 1, b = 2 } }, { nested = { b = 3 } } },
      {}
    )
    expect.deep_equal(resolved, { size = 1, nested = { a = 1, b = 3 } }, 'flat')
  end)

  spec.it('replaces lists instead of merging them', function()
    local resolved = config_cascade.resolve(
      { { items = { 'a', 'b', 'c' } }, { items = { 'x' } } },
      {}
    )
    expect.deep_equal(resolved.items, { 'x' }, 'list replaced')
  end)

  spec.it('gives every child the parent props', function()
    local resolved = config_cascade.resolve(
      { { icon = '*', l2 = { size = 2 } } },
      { LEVEL_AXIS }
    )
    expect.equal(resolved.l1.icon, '*', 'inherited by l1')
    expect.equal(resolved.l2.icon, '*', 'inherited by l2')
    expect.equal(resolved.l2.size, 2, 'own value kept')
  end)

  spec.it('lets a child override its parent', function()
    local resolved = config_cascade.resolve(
      { { icon = '*', l1 = { icon = '-' } } },
      { LEVEL_AXIS }
    )
    expect.equal(resolved.l1.icon, '-', 'child wins')
    expect.equal(resolved.l2.icon, '*', 'sibling inherits')
  end)

  spec.it('lets any user value beat any default value', function()
    local resolved = config_cascade.resolve(
      { { l1 = { icon = 'default' } }, { icon = 'user' } },
      { LEVEL_AXIS }
    )
    expect.equal(resolved.l1.icon, 'user', 'user global over default child')
  end)

  spec.it('orders layers from the outer axis to the inner one', function()
    local resolved = config_cascade.resolve({
      {
        icon = 'root',
        plain = { icon = 'kind' },
        l1 = { icon = 'level', plain = { color = 'own' } },
      },
    }, { LEVEL_AXIS, KIND_AXIS })
    expect.equal(resolved.plain.icon, 'kind', 'kind over root')
    expect.equal(resolved.l1.plain.icon, 'level', 'level over root kind')
    expect.equal(resolved.l1.plain.color, 'own', 'own leaf value')
    expect.equal(resolved.l2.plain.icon, 'kind', 'root kind for l2')
    expect.equal(resolved.l2.fancy.icon, 'root', 'root for the rest')
  end)

  spec.it('collects children under a container', function()
    local resolved = config_cascade.resolve({
      { icon = '*', languages = { lua = { size = 1 } } },
      { languages = { go = {} } },
    }, { { container = 'languages' } })
    expect.equal(resolved.languages.lua.icon, '*', 'default child')
    expect.equal(resolved.languages.lua.size, 1, 'default child value')
    expect.equal(resolved.languages.go.icon, '*', 'user child')
    expect.is_nil(resolved.languages.icon, 'container holds only children')
  end)

  spec.it('collects children matching a pattern', function()
    local resolved = config_cascade.resolve({
      { bar = '|', NOTE = { title = 'Note' } },
      { STAR = { title = 'Star' } },
    }, { { pattern = '^%u+$' } })
    expect.equal(resolved.NOTE.bar, '|', 'default child')
    expect.equal(resolved.STAR.bar, '|', 'user child')
    expect.equal(resolved.STAR.title, 'Star', 'user value')
  end)

  spec.it('never mutates the sources', function()
    local default_config = { icon = '*', l1 = { size = 1 } }
    local user_config = { l1 = { size = 2 } }
    config_cascade.resolve({ default_config, user_config }, { LEVEL_AXIS })
    expect.deep_equal(
      default_config,
      { icon = '*', l1 = { size = 1 } },
      'default'
    )
    expect.deep_equal(user_config, { l1 = { size = 2 } }, 'user')
  end)
end)
