local conceal_reader = require 'helpers.conceal_reader'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local MOD_NAME = 'html_block'
local BOLD_GROUP = 'ScaledMarkdownHtmlBold'
local COMMENT_GROUP = 'ScaledMarkdownHtmlComment'
local ICON_GROUP = 'ScaledMarkdownHtmlIcon'

---@return HtmlBlockConfigProps
local function html_block_config()
  return plugin_session.mod_config(MOD_NAME) --[[@as HtmlBlockConfigProps]]
end

---@param buf integer
---@return integer[]
local function concealed_line_rows(buf)
  ---@type integer[]
  local rows = {}
  for _, entry in ipairs(extmark_reader.list(buf)) do
    if entry.details.conceal_lines then rows[#rows + 1] = entry.row end
  end
  table.sort(rows)
  return rows
end

spec.describe('html_block render', function()
  spec.it('hides block tags and keeps their text', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { '<div align="center">', 'Title', '</div>' }
    )
    expect.equal(conceal_reader.visible_text(buf, 0), '', 'opening hidden')
    expect.equal(conceal_reader.visible_text(buf, 1), 'Title', 'text kept')
    expect.equal(conceal_reader.visible_text(buf, 2), '', 'closing hidden')
  end)

  spec.it('styles elements spread across rows', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { '<p>', '<strong>Bold</strong>', '</p>' }
    )
    expect.equal(conceal_reader.visible_text(buf, 1), 'Bold', 'tags hidden')
    expect.equal(
      conceal_reader.highlighted_text(buf, 1, BOLD_GROUP),
      'Bold',
      'bold content'
    )
  end)

  spec.it('conceals tags whose attributes span rows', function()
    local buf = plugin_session.render_only(MOD_NAME, {
      '<div>',
      '<img',
      '  src="a/logo.svg"',
      '  alt="Logo">',
      '</div>',
    })
    local image_tag = extmark_reader.find(
      buf,
      function(details, entry) return entry.row == 1 and details.conceal == '' end
    )
    expect.equal(image_tag.details.end_row, 3, 'concealed to the last row')
    expect.equal(image_tag.details.end_col, #'  alt="Logo">', 'tag end')
    expect.deep_equal(
      extmark_reader.find(buf, extmark_predicates.inline_on_row(1)).details.virt_text,
      {
        { html_block_config().elements.img.icon .. 'Logo', ICON_GROUP },
      },
      'image label on its first row'
    )
  end)

  spec.it('hides rows left empty by hidden tags', function()
    local buf = plugin_session.render_only(MOD_NAME, {
      '<div align="center">',
      '<img',
      '  alt="Logo">',
      '  <b>Title</b>',
      '</div>',
    })
    expect.deep_equal(concealed_line_rows(buf), { 0, 2, 4 }, 'empty rows')
  end)

  spec.it('keeps rows of visible comments', function()
    local buf = plugin_session.render_only(MOD_NAME, { '<!-- note -->' })
    expect.deep_equal(concealed_line_rows(buf), {}, 'comment row kept')
  end)

  spec.it('dims comment blocks', function()
    local buf = plugin_session.render_only(MOD_NAME, { '<!-- hidden note -->' })
    expect.equal(
      conceal_reader.highlighted_text(buf, 0, COMMENT_GROUP),
      '<!-- hidden note -->',
      'dimmed'
    )
  end)

  spec.it('sizes a picture inside its block to its own max_width', function()
    ---@type ImageRequestProps?
    local requested = nil
    stub.replace(image_service, 'is_available', function() return true end)
    stub.replace(
      image_source,
      'resolve',
      function() return { path = '/logo.png', reader = 'png', version = '0' } end
    )
    stub.replace(
      image_service,
      'request',
      ---@param request ImageRequestProps
      function(request)
        requested = request
        return nil
      end
    )
    plugin_session.render_only(
      MOD_NAME,
      { '<div>', '<img src="logo.png">', '</div>' },
      { max_width = 30 }
    )
    expect.equal(requested and requested.max_columns, 30, 'max columns')
  end)
end)
