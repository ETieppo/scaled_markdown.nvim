local expect = require 'harness.assertions'
local inlay_picture_size =
  require 'scaled_markdown.core.image.inlay_picture_size'
local spec = require 'harness.spec'

---@type InlinePictureOptionsProps
local OPTIONS = {
  font_size = 48,
  strut_depth = 1,
  strut_height = 3,
  css_font_size = 24,
  color = '#ffffff',
  max_width = 400,
}

---@param width number
---@param height number
---@param attributes? { width?: string, height?: string }
---@return (integer?)[]
local function resolve(width, height, attributes)
  return {
    inlay_picture_size.resolve(width, height, attributes or {}, OPTIONS),
  }
end

spec.describe('inlay_picture_size', function()
  spec.it(
    'grows a picture as much as the heading text',
    function() expect.deep_equal(resolve(50, 30), { 100, 60 }, 'twice as big') end
  )

  spec.it('follows the size asked for and keeps the proportions', function()
    expect.deep_equal(
      resolve(1000, 500, { width = '50' }),
      { 100, 50 },
      'width'
    )
    expect.deep_equal(
      resolve(1000, 500, { height = '50px' }),
      { 200, 100 },
      'height'
    )
    expect.deep_equal(
      resolve(1000, 500, { width = '25%' }),
      { 100, 50 },
      'percent of the line'
    )
  end)

  spec.it('turns down a picture that does not fit in the line', function()
    expect.deep_equal(resolve(200, 20), { 400, 40 }, 'as wide as the line')
    expect.deep_equal(resolve(201, 20), {}, 'too wide')
    expect.deep_equal(resolve(20, 192), { 40, 384 }, 'as tall as allowed')
    expect.deep_equal(resolve(20, 193), {}, 'too tall')
  end)

  spec.it(
    'never shrinks a picture to nothing',
    function()
      expect.deep_equal(resolve(100, 1, { width = '10' }), { 20, 1 }, 'thin')
    end
  )
end)
