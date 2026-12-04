local config_store = require 'scaled_markdown.core.config.config_store'
local expect = require 'harness.assertions'
local node_width = require 'scaled_markdown.core.render.node_width'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local WINDOW_WIDTH = 160
local NARROW_WINDOW_WIDTH = 50
local TOP_MAX_WIDTH = 80

---@param config ConfigProps
local function start(config)
  plugin_session.start(
    vim.tbl_extend('force', { renderer = 'plain', enabled = false }, config)
  )
end

---@param mod_name string
---@return table<string, any>
local function mod_node(mod_name) return config_store.get_mod_config(mod_name) end

---@param node MaxWidthProps
---@return integer
local function resolve(node) return node_width.resolve(WINDOW_WIDTH, node) end

spec.describe('node_width', function()
  spec.it('uses the full window width when max_width is unset', function()
    start {}
    expect.equal(resolve(mod_node 'table'), WINDOW_WIDTH, 'window width')
  end)

  spec.it('caps at the top-level max_width', function()
    start { max_width = TOP_MAX_WIDTH }
    expect.equal(resolve(mod_node 'table'), TOP_MAX_WIDTH, 'top level')
    expect.equal(
      node_width.resolve(NARROW_WINDOW_WIDTH, mod_node 'table'),
      NARROW_WINDOW_WIDTH,
      'narrower window wins'
    )
  end)

  spec.it('lets a mod override the top level, narrower or wider', function()
    start {
      max_width = TOP_MAX_WIDTH,
      mods = {
        table = { max_width = 40 },
        thematic_break = { max_width = 120 },
      },
    }
    expect.equal(resolve(mod_node 'table'), 40, 'narrower mod')
    expect.equal(resolve(mod_node 'thematic_break'), 120, 'wider mod')
    expect.equal(resolve(mod_node 'latex'), TOP_MAX_WIDTH, 'untouched mod')
  end)

  spec.it('lets a variant override its mod', function()
    start {
      mods = {
        heading = { max_width = 100, h1 = { max_width = 60 } },
        code_block = {
          max_width = 70,
          languages = { lua = { max_width = 90 } },
        },
      },
    }
    local heading = mod_node 'heading'
    expect.equal(resolve(heading.h1), 60, 'h1 variant')
    expect.equal(resolve(mod_node('code_block').languages.lua), 90, 'lua')
  end)

  spec.it('lets a variant that sets nothing inherit', function()
    start {
      max_width = TOP_MAX_WIDTH,
      mods = {
        heading = { max_width = 100, h1 = { max_width = 60 } },
        code_block = { max_width = 70 },
      },
    }
    local heading = mod_node 'heading'
    expect.equal(resolve(heading.h2), 100, 'h2 inherits the heading mod')
    expect.equal(resolve(heading.h1.graphics), 60, 'h1 renderer inherits h1')
    expect.equal(
      resolve(mod_node('code_block').languages.lua),
      70,
      'lua inherits the code_block mod'
    )
  end)

  spec.it('matches the documented example', function()
    start {
      max_width = TOP_MAX_WIDTH,
      mods = {
        table = { max_width = 120 },
        heading = { h1 = { max_width = 60 } },
      },
    }
    local heading = mod_node 'heading'
    expect.equal(resolve(heading.h1), 60, 'h1')
    expect.equal(resolve(heading.h2), TOP_MAX_WIDTH, 'h2')
    expect.equal(resolve(mod_node 'table'), 120, 'table')
    expect.equal(resolve(mod_node 'thematic_break'), TOP_MAX_WIDTH, 'break')
  end)
end)
