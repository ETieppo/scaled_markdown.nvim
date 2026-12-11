local expect = require 'harness.assertions'
local latex_picture_colors =
  require 'scaled_markdown.mods.latex.latex_picture_colors'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'latex'

---@param mod_config? table<string, any>
---@return LatexConfigProps
local function start(mod_config)
  plugin_session.start_with_only(MOD_NAME, mod_config)
  vim.api.nvim_set_hl(0, 'ScaledMarkdownLatex', { fg = 0x112233 })
  vim.api.nvim_set_hl(0, 'ScaledMarkdownLatexNumber', { fg = 0xff5555 })
  vim.api.nvim_set_hl(
    0,
    'ScaledMarkdownLatexOperator',
    { link = 'ScaledMarkdownLatex' }
  )
  return plugin_session.mod_config(MOD_NAME) --[[@as LatexConfigProps]]
end

spec.describe('latex_picture_colors', function()
  spec.it('draws math in the color of its highlight', function()
    local colors = latex_picture_colors.resolve(start())
    expect.equal(colors.base, '#112233', 'base')
    expect.equal(colors.by_class.number, '#ff5555', 'number')
    expect.is_nil(colors.by_class.operator, 'same color as the base')
  end)

  spec.it('follows links to find the color', function()
    local mod_config = start()
    vim.api.nvim_set_hl(0, 'ScaledMarkdownLatexTarget', { fg = 0x445566 })
    vim.api.nvim_set_hl(
      0,
      'ScaledMarkdownLatex',
      { link = 'ScaledMarkdownLatexTarget' }
    )
    expect.equal(
      latex_picture_colors.resolve(mod_config).base,
      '#445566',
      'base'
    )
  end)

  spec.it('falls back to the normal text color', function()
    local mod_config = start()
    vim.api.nvim_set_hl(0, 'ScaledMarkdownLatex', {})
    vim.api.nvim_set_hl(0, 'Normal', { fg = 0x778899 })
    expect.equal(
      latex_picture_colors.resolve(mod_config).base,
      '#778899',
      'base'
    )
  end)

  spec.it('uses one color when symbol highlighting is off', function()
    local colors =
      latex_picture_colors.resolve(start { highlight_symbols = false })
    expect.deep_equal(colors.by_class, {}, 'class colors')
  end)

  spec.it('uses the color the mod config sets', function()
    local colors = latex_picture_colors.resolve(start { fg = '#abcdef' })
    expect.equal(colors.base, '#abcdef', 'base')
    expect.deep_equal(colors.by_class, {}, 'class colors')
  end)
end)
