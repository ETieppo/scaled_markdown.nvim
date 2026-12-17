local conceal_reader = require 'helpers.conceal_reader'
local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

local LONG_TARGET = ('x'):rep(200)
local TITLE = ('# [Title](%s)'):format(LONG_TARGET)
local QUOTE_PREFIX = '> '
local IMAGE_ID = 7

---@param line string
---@param art TextArtProps?
---@return integer
local function render(line, art)
  plugin_session.start_with_only('heading', { icon = '' })
  stub.replace(text_art_service, 'request', function() return art end)
  return plugin_session.render_lines { line }
end

---@return TextArtProps
local function build_art()
  return { lines = { 'ART1', 'ART2' }, renderer = 'typeface' }
end

spec.describe('heading on a line that wraps', function()
  spec.before_each(function()
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
  end)

  spec.after_each(function()
    vim.wo.wrap = true
    vim.wo.conceallevel = 0
  end)

  spec.it('hides its text below the art', function()
    local buf = render(TITLE, build_art())
    expect.equal(conceal_reader.visible_text(buf, 0), '', 'nothing left')
  end)

  spec.it('hides its text below a title of one line', function()
    local buf = render(TITLE, nil)
    expect.equal(conceal_reader.visible_text(buf, 0), '', 'nothing left')
  end)

  spec.it('keeps the marker of the quote it is in', function()
    local buf = render(QUOTE_PREFIX .. TITLE, build_art())
    expect.equal(conceal_reader.visible_text(buf, 0), QUOTE_PREFIX, 'marker')
  end)

  spec.it('keeps the text of a line that fits', function()
    local buf = render('# Title', build_art())
    expect.equal(conceal_reader.visible_text(buf, 0), '# Title', 'kept')
  end)

  spec.it('keeps its text where nothing is hidden or wrapped', function()
    plugin_session.start_with_only('heading', { icon = '' }, {
      window_options = { conceallevel = 0, concealcursor = '' },
    })
    stub.replace(text_art_service, 'request', build_art)
    vim.wo.conceallevel = 0
    local buf = plugin_session.render_lines { TITLE }
    expect.equal(conceal_reader.visible_text(buf, 0), TITLE, 'no conceal')
    vim.wo.conceallevel = 2
    vim.wo.wrap = false
    plugin_session.render(buf)
    expect.equal(conceal_reader.visible_text(buf, 0), TITLE, 'no wrap')
  end)

  spec.it('marks the picture that takes the place of its text', function()
    local art = build_art()
    art.positioned_image_id = IMAGE_ID
    local placement = image_placement_registry.list(render(TITLE, art))[1]
    expect.equal(placement.image_id, IMAGE_ID, 'picture')
    expect.truthy(placement.hides_source, 'wrapped')
    placement = image_placement_registry.list(render('# Title', art))[1]
    expect.falsy(placement.hides_source, 'fits')
  end)
end)
