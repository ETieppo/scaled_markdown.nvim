local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local table_cell_picture =
  require 'scaled_markdown.mods.table.table_cell_picture'

spec.describe('table_cell_picture', function()
  ---@type table<string, string>
  local src_by_cell = {
    ['![a](a.png)'] = 'a.png',
    ['![](a.png)'] = 'a.png',
    ['![a](a.png "A title")'] = 'a.png',
    ['![a](a(1).png)'] = 'a(1).png',
    ['![a](<my a.png>)'] = '<my a.png>',
    ['[![a](a.png)](https://x.y)'] = 'a.png',
    ['<a href="x"><img src="a.png"></a>'] = 'a.png',
  }
  for cell, src in vim.spairs(src_by_cell) do
    spec.it('reads ' .. cell, function()
      local request = table_cell_picture.parse(cell)
      expect.truthy(request, 'found')
      expect.equal(request and request.src, src, 'source')
    end)
  end

  for _, cell in ipairs {
    '',
    'text',
    'see ![a](a.png)',
    '![a](a.png) text',
    '![a](a.png) ![b](b.png)',
    '<img src="a.png"> text',
    '<img src="a.png"><img src="b.png">',
    '`![a](a.png)`',
    '[a](a.png)',
  } do
    spec.it(
      ('leaves %q as text'):format(cell),
      function() expect.equal(table_cell_picture.parse(cell), nil, 'picture') end
    )
  end

  spec.it(
    'reads the size of an image tag',
    function()
      expect.deep_equal(
        table_cell_picture.parse '<img src="a.png" width="50%" height="20">',
        { src = 'a.png', width = '50%', height = '20' },
        'size'
      )
    end
  )

  spec.it(
    'reads how a video plays',
    function()
      expect.deep_equal(
        table_cell_picture.parse '<video src="a.mp4" autoplay></video>',
        { src = 'a.mp4', video = { autoplay = true, loop = false } },
        'video'
      )
    end
  )
end)
