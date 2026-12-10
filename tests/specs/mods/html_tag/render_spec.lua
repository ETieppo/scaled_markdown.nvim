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
  spec.it(
    'finds an opening tag the parser misses for a bare attribute',
    function()
      local buf = plugin_session.render_only(
        MOD_NAME,
        { 'a <b hidden title="x">bold</b> z' }
      )
      expect.equal(
        conceal_reader.visible_text(buf, 0),
        'a bold z',
        'tags hidden'
      )
    end
  )

  spec.it('recovers a missed opening tag after a paired one', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { 'a <b>x</b> b', 'c <b hidden title="y">z</b> d' }
    )
    expect.equal(conceal_reader.visible_text(buf, 0), 'a x b', 'first line')
    expect.equal(conceal_reader.visible_text(buf, 1), 'c z d', 'second line')
  end)

  spec.it('recovers the missed tag around a nested one of its name', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { 'a <b hidden title="x"><b title="y">z</b></b> c' }
    )
    expect.equal(conceal_reader.visible_text(buf, 0), 'a z c', 'tags hidden')
  end)

  spec.it('recovers the missed tag inside one of its name', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { 'a <b title="y"><b hidden title="x">z</b></b> c' }
    )
    expect.equal(conceal_reader.visible_text(buf, 0), 'a z c', 'tags hidden')
  end)

  spec.it('recovers nested missed tags of one name', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { 'a <b hidden title="x"><b hidden title="y">z</b></b> c' }
    )
    expect.equal(conceal_reader.visible_text(buf, 0), 'a z c', 'tags hidden')
  end)

  spec.it('leaves a backslash-escaped tag alone', function()
    local buf =
      plugin_session.render_only(MOD_NAME, { '\\<b hidden title="x">bold</b>' })
    expect.matches(
      conceal_reader.visible_text(buf, 0),
      '<b hidden',
      'escaped tag kept'
    )
  end)

  spec.it('leaves a tag inside a code span alone', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { '`<b hidden title="x">` and </b>' }
    )
    expect.matches(
      conceal_reader.visible_text(buf, 0),
      '<b hidden',
      'code span kept'
    )
  end)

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

  spec.it('labels a video that is not drawn', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { 'see <video src="media/clip.mp4"></video> here' }
    )
    expect.equal(
      conceal_reader.visible_text(buf, 0),
      'see  here',
      'tags hidden'
    )
    expect.deep_equal(
      inline_texts(buf),
      { html_tag_config().elements.video.icon .. 'clip.mp4' },
      'video label'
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
