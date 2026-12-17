local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

local SMALL_PICTURE = 'small.png'
local LARGE_PICTURE = 'large.png'
---@type string[]
local MOD_NAMES = { 'heading', 'image', 'html_tag' }

---@type { text: string, style: TextArtStyleProps }[]
local requests = {}
---@type ImageSourceProps|false|nil
local generated_source = nil

---@param line string
---@param renderer? RendererEnum
---@return integer
local function render_heading(line, renderer)
  local folder = vim.fn.tempname()
  generated_cache_folder.write_png(folder .. '/' .. SMALL_PICTURE, 40, 30)
  generated_cache_folder.write_png(folder .. '/' .. LARGE_PICTURE, 8000, 30)
  plugin_session.start_with_mods(
    MOD_NAMES,
    {},
    { renderer = renderer or RENDERER_ENUM.GRAPHICS }
  )
  local buf = buffer_factory.from_lines { line, '', 'end' }
  vim.api.nvim_buf_set_name(buf, folder .. '/doc.md')
  requests = {}
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@return integer[]
local function inlaid_columns(buf)
  ---@type integer[]
  local columns = {}
  for column = 0, #vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] do
    if inlaid_picture_registry.includes(buf, 0, column) then
      columns[#columns + 1] = column
    end
  end
  return columns
end

spec.describe('heading pictures', function()
  spec.before_each(function()
    generated_source = { path = 'out.png', reader = 'png', version = '0' }
    stub.replace(graphics_renderer, 'is_available', function() return true end)
    stub.replace(magick_source, 'is_available', function() return true end)
    stub.replace(
      terminal_capability,
      'protocol',
      function() return GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER end
    )
    stub.replace(
      terminal_cell_size,
      'resolve',
      function() return { width = 10, height = 20 } end
    )
    stub.replace(
      generated_picture,
      'request',
      function() return generated_source end
    )
    stub.replace(text_art_service, 'request', function(text, style_by_renderer)
      requests[#requests + 1] =
        { text = text, style = style_by_renderer[RENDERER_ENUM.GRAPHICS] }
      return nil
    end)
  end)

  spec.it('draws a small image in the line of the heading', function()
    for line, column in pairs {
      ['# Project ![Logo](small.png)'] = 10,
      ['# Project <img src="small.png" alt="Logo">'] = 10,
      ['## [Project ![Logo](small.png)](u)'] = 12,
    } do
      local buf = render_heading(line)
      expect.deep_equal(inlaid_columns(buf), { column }, line .. ' place')
      expect.equal(requests[1].text, 'Project Logo', line .. ' text')
      expect.deep_equal(requests[1].style.inlay_paths, { 'out.png' }, line)
      expect.deep_equal(requests[1].style.inlay_keeps_colors, { true }, line)
      expect.equal(
        requests[1].style.inlay_text,
        'Project ' .. graphics_inlay.character(1),
        line .. ' inlay'
      )
    end
  end)

  spec.it('leaves an image too wide for the line to be drawn below', function()
    local buf = render_heading '# A ![Wide](large.png) and ![Logo](small.png)'
    expect.equal(requests[1].text, 'A Wide and Logo', 'text')
    expect.equal(
      requests[1].style.inlay_text,
      'A Wide and ' .. graphics_inlay.character(1),
      'only the small one'
    )
    expect.deep_equal(inlaid_columns(buf), { 4, 27 }, 'place')
  end)

  spec.it('holds the place of an image that is being prepared', function()
    generated_source = nil
    local buf = render_heading '# Project ![Logo](small.png)'
    expect.is_nil(requests[1].style.inlay_paths, 'label for now')
    expect.deep_equal(inlaid_columns(buf), { 10 }, 'place')
  end)

  spec.it('gives the place back when an image fails', function()
    generated_source = false
    local buf = render_heading '# Project ![Logo](small.png)'
    expect.equal(requests[1].text, 'Project Logo', 'label')
    expect.deep_equal(inlaid_columns(buf), {}, 'place')
  end)

  spec.it('draws a heading that is only an image without a label', function()
    render_heading '# ![](small.png)'
    expect.equal(#requests, 1, 'small image')
    render_heading '# ![](large.png)'
    expect.equal(#requests, 0, 'large image')
  end)

  spec.it('takes no image while another renderer draws headings', function()
    local buf =
      render_heading('# Project ![Logo](small.png)', RENDERER_ENUM.TYPEFACE)
    expect.deep_equal(inlaid_columns(buf), {}, 'place')
  end)

  spec.it('forgets the images when the plugin stops drawing', function()
    local buf = render_heading '# Project ![Logo](small.png)'
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, { '# Project' })
    plugin_session.render(buf)
    vim.api.nvim_buf_set_lines(
      buf,
      0,
      1,
      false,
      { '# Project ![Logo](large.png)' }
    )
    expect.deep_equal(inlaid_columns(buf), {}, 'place')
  end)
end)
