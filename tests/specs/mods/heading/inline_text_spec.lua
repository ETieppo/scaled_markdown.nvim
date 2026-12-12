local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local expect = require 'harness.assertions'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local inline_text = require 'scaled_markdown.mods.heading.inline_text'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local TEXT = 'a $x$ b $y$'

---@param second_source ImageSourceProps|false|nil
---@return InlineSpanProps[]
local function build_spans(second_source)
  return {
    {
      start_index = 3,
      end_index = 5,
      text = 'X',
      chunks = {},
      request_picture = function()
        return { path = 'x.png', reader = 'png', version = '0' }
      end,
    },
    {
      start_index = 9,
      end_index = 11,
      text = 'Y',
      chunks = {},
      request_picture = function() return second_source end,
    },
  }
end

---@param spans InlineSpanProps[]
---@return TextArtStyleProps
local function add_pictures(spans)
  local style = { font = 'Sans', line_height_cells = 2 }
  inline_text.add_pictures(TEXT, spans, { [RENDERER_ENUM.GRAPHICS] = style })
  return style
end

spec.describe('heading inline text', function()
  spec.before_each(function()
    stub.replace(graphics_renderer, 'is_available', function() return true end)
    stub.replace(magick_source, 'is_available', function() return true end)
  end)

  spec.it('replaces formulas with their text', function()
    expect.equal(inline_text.to_plain(TEXT, build_spans()), 'a X b Y', 'text')
    expect.equal(inline_text.to_plain(TEXT, {}), TEXT, 'no formulas')
  end)

  spec.it('drops markdown syntax around the text', function()
    expect.equal(
      inline_text.to_plain(
        'Currently [@codegig-br](https://github.com/codegig-br)',
        {}
      ),
      'Currently @codegig-br',
      'link'
    )
    expect.equal(
      inline_text.to_plain('plain **bold** and `code`', {}),
      'plain bold and code',
      'emphasis and code'
    )
    expect.equal(
      inline_text.to_plain('**[link](https://a.b)** end', {}),
      'link end',
      'nested'
    )
  end)

  spec.it('drops syntax around formulas', function()
    local spans = {
      {
        start_index = 4,
        end_index = 6,
        text = 'X',
        chunks = {},
        request_picture = function() end,
      },
    }
    expect.equal(inline_text.to_plain('a *$x$* b', spans), 'a X b', 'text')
  end)

  spec.it('marks the place of each picture', function()
    local style = add_pictures(
      build_spans { path = 'y.png', reader = 'png', version = '0' }
    )
    expect.deep_equal(style.inlay_paths, { 'x.png', 'y.png' }, 'paths')
    expect.equal(
      style.inlay_text,
      ('a %s b %s'):format(
        graphics_inlay.character(1),
        graphics_inlay.character(2)
      ),
      'text'
    )
  end)

  spec.it('waits until every picture is ready', function()
    expect.is_nil(add_pictures(build_spans(nil)).inlay_paths, 'pending')
    expect.is_nil(add_pictures(build_spans(false)).inlay_paths, 'failed')
  end)
end)
