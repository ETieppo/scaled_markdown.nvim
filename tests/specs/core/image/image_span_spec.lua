local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_span = require 'scaled_markdown.core.image.image_span'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type InlinePictureOptionsProps
local OPTIONS = {
  font_size = 32,
  strut_depth = 1,
  strut_height = 3,
  css_font_size = 16,
  color = '#ffffff',
  max_width = 300,
}

---@param width integer
---@param height integer
---@return string
local function write_picture(width, height)
  local path = vim.fn.tempname() .. '.png'
  generated_cache_folder.write_png(path, width, height)
  return path
end

---@param src string
---@return InlineSpanProps
local function build(src)
  local buf = buffer_factory.from_lines { 'text' }
  vim.api.nvim_buf_set_name(buf, vim.fn.tempname() .. '.md')
  return image_span.build(buf, {
    start_col = 2,
    end_col = 9,
    label = 'Logo',
    chunks = { { 'Logo', 'Normal' } },
    src = src,
  })
end

spec.describe('image_span', function()
  spec.it('asks for a picture at the size of the line', function()
    ---@type GeneratedPictureRequestProps[]
    local requests = {}
    stub.replace(generated_picture, 'request', function(request)
      requests[#requests + 1] = request
      return { path = 'out.png', reader = 'png', version = '0' }
    end)
    local span = build(write_picture(40, 30))
    expect.deep_equal(
      { span.start_index, span.end_index, span.text },
      { 3, 9, 'Logo' },
      'range and label'
    )
    expect.truthy(span.keeps_picture_colors, 'own colors')
    expect.truthy(span.can_draw_picture(OPTIONS), 'fits')
    expect.equal(span.request_picture(OPTIONS).path, 'out.png', 'picture')
    local job = requests[1].options --[[@as InlayPictureJobOptionsProps]]
    expect.deep_equal(
      { job.width, job.height, job.depth },
      { 80, 60, 32 },
      'size and room below the baseline'
    )
  end)

  spec.it('keeps the label of a picture it cannot draw', function()
    for name, src in pairs {
      ['too wide'] = write_picture(151, 30),
      ['missing file'] = '/missing/picture.png',
      ['another site'] = 'https://example.com/a.png',
    } do
      local span = build(src)
      expect.falsy(span.can_draw_picture(OPTIONS), name)
      expect.equal(span.text, 'Logo', name .. ' label')
    end
  end)

  spec.it('draws nothing where the text has no size', function()
    local span = build(write_picture(40, 30))
    expect.is_nil(span.request_picture(), 'table cell')
  end)

  spec.it('leaves out a picture made for the other theme', function()
    vim.o.background = 'dark'
    local span = build 'a.png#gh-light-mode-only'
    expect.equal(span.text, '', 'text')
    expect.deep_equal(span.chunks, {}, 'chunks')
    expect.is_nil(span.request_picture, 'picture')
  end)
end)
