local expect = require 'harness.assertions'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local spec = require 'harness.spec'

---@param text string
---@return string[]
local function hidden_texts(text)
  ---@type string[]
  local texts = {}
  for _, range in ipairs(inline_markup.syntax_ranges(text)) do
    texts[#texts + 1] = text:sub(range.start_index, range.end_index)
  end
  table.sort(texts)
  return texts
end

spec.describe('inline_markup', function()
  spec.it('finds emphasis and code delimiters', function()
    expect.deep_equal(
      hidden_texts 'a **b** _c_ ~~d~~',
      { '*', '*', '*', '*', '_', '_', '~', '~', '~', '~' },
      'emphasis'
    )
    expect.deep_equal(hidden_texts 'a `b` c', { '`', '`' }, 'code')
  end)

  spec.it('keeps only the text of a link', function()
    expect.deep_equal(
      hidden_texts 'Currently [@codegig-br](https://github.com/codegig-br)',
      { '[', '](https://github.com/codegig-br)' },
      'inline link'
    )
    expect.deep_equal(
      hidden_texts 'see [docs][ref]',
      { '[', '][ref]' },
      'reference link'
    )
  end)

  spec.it('drops autolink brackets and escape backslashes', function()
    expect.deep_equal(
      hidden_texts 'at <https://example.com>',
      { '<', '>' },
      'autolink'
    )
    expect.deep_equal(hidden_texts [[1\. not a list]], { '\\' }, 'escape')
  end)

  spec.it('finds the text of each link', function()
    ---@param text string
    ---@return string[]
    local function link_texts(text)
      ---@type string[]
      local texts = {}
      for _, range in ipairs(inline_markup.link_text_ranges(text)) do
        texts[#texts + 1] = text:sub(range.start_index, range.end_index)
      end
      return texts
    end
    expect.deep_equal(
      link_texts 'a [b **c**](u) and [d][ref] at <https://e.f>',
      { 'b **c**', 'd', 'https://e.f' },
      'links'
    )
    expect.deep_equal(link_texts '[WIP] notes', {}, 'shortcut')
    expect.deep_equal(link_texts 'plain', {}, 'plain')
  end)

  spec.it('leaves brackets that are not a link', function()
    expect.deep_equal(hidden_texts '[WIP] notes', {}, 'shortcut')
    expect.deep_equal(hidden_texts 'plain words', {}, 'plain')
  end)
end)
