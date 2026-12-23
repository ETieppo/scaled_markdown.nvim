local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local text_inline_styles = require 'scaled_markdown.mods.text.inline_styles'

---@param text string
---@param mod_config? table<string, any>
---@return [string, string][]
local function styled_texts(text, mod_config)
  plugin_session.start_with_only('text', mod_config)
  ---@type [string, string][]
  local texts = {}
  for _, style in
    ipairs(
      text_inline_styles.read(
        text,
        { mod_config = plugin_session.mod_config 'text' }
      )
    )
  do
    texts[#texts + 1] =
      { text:sub(style.start_index, style.end_index), style.highlight }
  end
  return texts
end

spec.describe('text inline styles', function()
  spec.it('gives each kind of emphasis its group', function()
    expect.deep_equal(styled_texts '**a** and _b_', {
      { '**a**', 'ScaledMarkdownTextStrongEmphasis' },
      { '_b_', 'ScaledMarkdownTextEmphasis' },
    }, 'emphasis')
    expect.contains(
      vim.tbl_map(
        ---@param styled_text [string, string]
        ---@return string
        function(styled_text) return styled_text[2] end,
        styled_texts '~~c~~'
      ),
      'ScaledMarkdownTextStrikethrough',
      'strikethrough'
    )
  end)

  spec.it('finds nothing in a text without emphasis', function()
    expect.deep_equal(styled_texts 'plain', {}, 'plain')
    expect.deep_equal(styled_texts '2 * 3 and a_b_c', {}, 'literal')
  end)
end)
