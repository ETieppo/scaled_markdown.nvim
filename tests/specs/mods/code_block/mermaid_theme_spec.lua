local color_math = require 'scaled_markdown.core.highlight.color_math'
local expect = require 'harness.assertions'
local mermaid_theme = require 'scaled_markdown.mods.code_block.mermaid_theme'
local spec = require 'harness.spec'

---@class ThemeColorsProps
---@field background string
---@field text string
---@field accent string
---@field comment string

---@type ThemeColorsProps
local DARK = {
  background = '#282a36',
  text = '#f8f8f2',
  accent = '#bd93f9',
  comment = '#6272a4',
}
---@type ThemeColorsProps
local LIGHT = {
  background = '#ffffff',
  text = '#24292f',
  accent = '#8250df',
  comment = '#6e7781',
}

---@param background_option string
---@param colors ThemeColorsProps
local function use_colorscheme(background_option, colors)
  vim.o.background = background_option
  vim.api.nvim_set_hl(0, 'Normal', { fg = colors.text, bg = colors.background })
  vim.api.nvim_set_hl(0, 'Function', { fg = colors.accent })
  vim.api.nvim_set_hl(0, 'Comment', { fg = colors.comment })
end

---@param colors ThemeColorsProps
---@param ratio number
---@return string
local function blend(colors, ratio)
  return color_math.interpolate_hex({ colors.background, colors.text }, ratio)
end

---@param colors ThemeColorsProps
---@param is_dark boolean
local function expect_variables(colors, is_dark)
  local variables = mermaid_theme.variables()
  expect.equal(variables.darkMode, is_dark, 'dark mode')
  expect.equal(variables.background, colors.background, 'background')
  expect.equal(variables.primaryTextColor, colors.text, 'text')
  expect.equal(variables.textColor, colors.text, 'labels')
  expect.equal(variables.primaryColor, blend(colors, 0.15), 'node fill')
  expect.equal(variables.secondaryColor, blend(colors, 0.25), 'second fill')
  expect.equal(variables.tertiaryColor, blend(colors, 0.08), 'third fill')
  expect.equal(variables.primaryBorderColor, colors.accent, 'border')
  expect.equal(variables.lineColor, colors.comment, 'line')
  expect.equal(variables.edgeLabelBackground, colors.background, 'label box')
end

spec.describe('mermaid_theme', function()
  spec.it('takes its colors from a dark colorscheme', function()
    use_colorscheme('dark', DARK)
    expect_variables(DARK, true)
  end)

  spec.it('takes its colors from a light colorscheme', function()
    use_colorscheme('light', LIGHT)
    expect_variables(LIGHT, false)
  end)

  spec.it('blends borders and lines when the groups have no color', function()
    use_colorscheme('dark', DARK)
    for _, group in ipairs { 'Function', 'Special', 'Statement' } do
      vim.api.nvim_set_hl(0, group, {})
    end
    for _, group in ipairs { 'Comment', 'NonText' } do
      vim.api.nvim_set_hl(0, group, {})
    end
    local variables = mermaid_theme.variables()
    expect.equal(variables.primaryBorderColor, blend(DARK, 0.6), 'border')
    expect.equal(variables.lineColor, blend(DARK, 0.5), 'line')
  end)

  spec.it('encodes the same colors the same way', function()
    use_colorscheme('dark', DARK)
    local dark = mermaid_theme.encode()
    use_colorscheme('light', LIGHT)
    local light = mermaid_theme.encode()
    use_colorscheme('dark', DARK)
    expect.equal(mermaid_theme.encode(), dark, 'back to dark')
    expect.not_equal(light, dark, 'light differs')
    local decoded = vim.json.decode(dark)
    expect.equal(decoded.theme, 'base', 'theme')
    expect.equal(decoded.themeVariables.lineColor, DARK.comment, 'variables')
  end)

  spec.it('keeps diagrams at their own width', function()
    local decoded = vim.json.decode(mermaid_theme.encode())
    for _, diagram in ipairs { 'flowchart', 'sequence', 'state', 'class', 'er' } do
      expect.equal(decoded[diagram].useMaxWidth, false, diagram)
    end
    expect.is_nil(decoded.gantt, 'a chart that fills its page keeps doing so')
  end)
end)
