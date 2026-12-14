local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local mermaid_diagram =
  require 'scaled_markdown.mods.code_block.mermaid_diagram'
local mermaid_generator =
  require 'scaled_markdown.mods.code_block.mermaid_generator'
local mermaid_theme = require 'scaled_markdown.mods.code_block.mermaid_theme'
local spec = require 'harness.spec'

---@type CodeBlockDiagramProps
local DIAGRAM = {
  enabled = true,
  command = 'mmdc',
  puppeteer_config = '~/puppeteer.json',
}

spec.describe('mermaid_diagram', function()
  spec.it('asks the mermaid generator for a picture at scale 2', function()
    local request = mermaid_diagram.request(DIAGRAM)
    local encoded = mermaid_theme.encode()
    expect.equal(request.generator, mermaid_generator.GENERATOR, 'generator')
    expect.deep_equal(request.key_parts, { encoded, '2' }, 'key parts')
    expect.deep_equal(request.options, {
      command = 'mmdc',
      puppeteer_config = '~/puppeteer.json',
      mermaid_config = encoded,
      scale = 2,
    }, 'options')
  end)

  spec.it('makes a new picture when the colorscheme changes', function()
    vim.api.nvim_set_hl(0, 'Normal', { fg = '#f8f8f2', bg = '#282a36' })
    local dark = mermaid_diagram.request(DIAGRAM).key_parts
    vim.api.nvim_set_hl(0, 'Normal', { fg = '#24292f', bg = '#ffffff' })
    expect.not_equal(
      mermaid_diagram.request(DIAGRAM).key_parts[1],
      dark[1],
      'key'
    )
  end)

  spec.it('shows the picture at its width before scaling', function()
    local path = vim.fn.tempname() .. '.png'
    generated_cache_folder.write_png(path, 1568, 356)
    local resolve_width = mermaid_diagram.request(DIAGRAM).resolve_width
    expect.equal(
      resolve_width { path = path, reader = 'png', version = '1' },
      '784',
      'CSS pixels'
    )
    expect.is_nil(
      resolve_width { path = path .. '.missing', reader = 'png', version = '1' },
      'missing picture'
    )
  end)
end)
