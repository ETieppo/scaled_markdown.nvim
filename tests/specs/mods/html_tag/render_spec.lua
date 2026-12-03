local conceal_reader = require 'helpers.conceal_reader'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'html_tag'
local BOLD_GROUP = 'ScaledMarkdownHtmlBold'
local KEYBOARD_GROUP = 'ScaledMarkdownHtmlKeyboard'
local COMMENT_GROUP = 'ScaledMarkdownHtmlComment'
local LINK_GROUP = 'ScaledMarkdownHtmlLink'
local ICON_GROUP = 'ScaledMarkdownHtmlIcon'

---@return HtmlTagConfigProps
local function html_tag_config()
  return plugin_session.mod_config(MOD_NAME) --[[@as HtmlTagConfigProps]]
end

---@param buf integer
---@return string[]
local function inline_texts(buf)
  return vim.tbl_map(
    ---@param entry ExtmarkEntryProps
    ---@return string
    function(entry) return extmark_reader.virt_text_string(entry.details) end,
    extmark_reader.find_all(buf, extmark_predicates.is_inline)
  )
end

spec.describe('html_tag render', function()
  spec.it('hides tags and highlights the element content', function()
    local buf = plugin_session.render_only(MOD_NAME, { 'a <b>bold</b> z' })
    expect.equal(conceal_reader.visible_text(buf, 0), 'a bold z', 'tags hidden')
    expect.equal(
      conceal_reader.highlighted_text(buf, 0, BOLD_GROUP),
      'bold',
      'bold content'
    )
  end)

  spec.it('pads keyboard keys', function()
    local buf = plugin_session.render_only(MOD_NAME, { '<kbd>Ctrl</kbd>' })
    expect.equal(conceal_reader.visible_text(buf, 0), 'Ctrl', 'tags hidden')
    expect.deep_equal(inline_texts(buf), { ' ', ' ' }, 'padding both sides')
    expect.equal(
      conceal_reader.highlighted_text(buf, 0, KEYBOARD_GROUP),
      'Ctrl',
      'key highlight'
    )
  end)

  spec.it('leaves tags inside code spans untouched', function()
    local buf = plugin_session.render_only(MOD_NAME, { '`<b>x</b>`' })
    expect.equal(#extmark_reader.list(buf), 0, 'no extmarks')
  end)

  spec.it('hides void elements and labels images', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { 'a<br>b <img src="dir/logo.png" alt="Logo">' }
    )
    expect.equal(conceal_reader.visible_text(buf, 0), 'ab ', 'tags hidden')
    expect.deep_equal(
      extmark_reader.find(buf, extmark_predicates.is_inline).details.virt_text,
      { { html_tag_config().elements.img.icon .. 'Logo', ICON_GROUP } },
      'image label'
    )
  end)

  spec.it('falls back to the image file name without alt text', function()
    local buf =
      plugin_session.render_only(MOD_NAME, { 'see <img src="dir/logo.png"/>' })
    expect.deep_equal(
      inline_texts(buf),
      { html_tag_config().elements.img.icon .. 'logo.png' },
      'file name label'
    )
  end)

  spec.it('renders anchors as links with an icon', function()
    local buf =
      plugin_session.render_only(MOD_NAME, { '<a href="https://x.y">site</a>' })
    expect.equal(conceal_reader.visible_text(buf, 0), 'site', 'label only')
    expect.deep_equal(
      inline_texts(buf),
      { html_tag_config().elements.a.icon },
      'icon'
    )
    expect.equal(
      conceal_reader.highlighted_text(buf, 0, LINK_GROUP),
      'site',
      'link highlight'
    )
  end)

  spec.it('dims comments by default and conceals them on request', function()
    local dimmed = plugin_session.render_only(MOD_NAME, { 'a <!-- note --> b' })
    expect.equal(
      conceal_reader.highlighted_text(dimmed, 0, COMMENT_GROUP),
      '<!-- note -->',
      'dimmed comment'
    )
    local concealed = plugin_session.render_only(
      MOD_NAME,
      { 'a <!-- note --> b' },
      { conceal_comments = true }
    )
    expect.equal(
      conceal_reader.visible_text(concealed, 0),
      'a  b',
      'hidden comment'
    )
  end)

  spec.it('only hides the tags of unknown elements', function()
    local buf = plugin_session.render_only(MOD_NAME, { '<span>plain</span>' })
    expect.equal(conceal_reader.visible_text(buf, 0), 'plain', 'plain content')
    expect.is_nil(
      extmark_reader.find(
        buf,
        function(details) return details.hl_group ~= nil end
      ),
      'no highlight'
    )
  end)

  spec.it('uses configured element styles', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { '<span>x</span>' },
      { elements = { span = { highlight = BOLD_GROUP } } }
    )
    expect.equal(
      conceal_reader.highlighted_text(buf, 0, BOLD_GROUP),
      'x',
      'custom style'
    )
  end)
end)
