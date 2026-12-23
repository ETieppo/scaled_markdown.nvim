local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local link_inline_styles = require 'scaled_markdown.mods.link.inline_styles'

local LINK_GROUP = 'ScaledMarkdownLinkText'

---@param text string
---@param mod_config? table<string, any>
---@return [string, string][]
local function styled_texts(text, mod_config)
  plugin_session.start_with_only('link', mod_config)
  ---@type [string, string][]
  local texts = {}
  for _, style in
    ipairs(
      link_inline_styles.read(
        text,
        { mod_config = plugin_session.mod_config 'link' }
      )
    )
  do
    texts[#texts + 1] =
      { text:sub(style.start_index, style.end_index), style.highlight }
  end
  return texts
end

spec.describe('link inline styles', function()
  spec.it('covers the text of each kind of link', function()
    expect.deep_equal(styled_texts '[a](u) [b][ref] <https://e.f>', {
      { 'a', LINK_GROUP },
      { 'b', LINK_GROUP },
      { 'https://e.f', LINK_GROUP },
    }, 'links')
    expect.deep_equal(styled_texts '[WIP] notes', {}, 'not a link')
  end)

  spec.it('uses the colors and switches of each kind of link', function()
    local texts = styled_texts(
      '[a](u) <https://e.f>',
      { fg = '#112233', autolink = { enabled = false } }
    )
    expect.equal(#texts, 1, 'only the labeled link')
    expect.equal(
      vim.api.nvim_get_hl(0, { name = texts[1][2] }).fg,
      0x112233,
      'color'
    )
  end)
end)
