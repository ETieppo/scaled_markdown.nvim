local expect = require 'harness.assertions'
local image_prefix = require 'scaled_markdown.core.image.image_prefix'
local spec = require 'harness.spec'

local IMAGE = '![a](a.png)'

---@param prefix string
---@param suffix? string
---@return boolean
local function stands_alone(prefix, suffix)
  return image_prefix.stands_alone(
    prefix .. IMAGE .. (suffix or ''),
    { start_col = #prefix, end_col = #prefix + #IMAGE }
  )
end

spec.describe('image_prefix', function()
  for _, prefix in ipairs {
    '',
    '   ',
    '- ',
    '  * ',
    '+ ',
    '12. ',
    '3) ',
    '- [ ] ',
    '1. [x] ',
    '> ',
    '>',
    '> > - ',
    '- > ',
  } do
    spec.it(
      ('lets a picture follow %q'):format(prefix),
      function() expect.truthy(stands_alone(prefix), 'alone') end
    )
  end

  for _, prefix in ipairs { 'see ', '- see ', '> a ', '-', '| ', '1.' } do
    spec.it(
      ('keeps an image beside the text %q'):format(prefix),
      function() expect.falsy(stands_alone(prefix), 'alone') end
    )
  end

  spec.it('keeps an image with text after it', function()
    expect.falsy(stands_alone('- ', ' more'), 'text')
    expect.truthy(stands_alone('- ', '  '), 'spaces')
  end)

  spec.it(
    'measures the markers before the content',
    function() expect.equal(image_prefix.measure '> - [x] <img>', 8, 'bytes') end
  )
end)
