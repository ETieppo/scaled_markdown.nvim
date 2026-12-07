local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_line_conceal =
  require 'scaled_markdown.core.window.picture_line_conceal'
local spec = require 'harness.spec'

local PICTURE_ROW = 1

---@param hides_source boolean?
---@return integer
local function open_picture(hides_source)
  local buf = buffer_factory.from_lines { 'a', '![cat](cat.png)', 'b' }
  vim.wo.concealcursor = ''
  image_placement_registry.add(
    buf,
    { row = PICTURE_ROW, col = 0, image_id = 1, hides_source = hides_source }
  )
  return buf
end

---@param buf integer
---@param row integer
---@return string
local function concealcursor_on(buf, row)
  vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
  picture_line_conceal.update(buf)
  return vim.wo.concealcursor
end

spec.describe('picture_line_conceal', function()
  spec.it('keeps the source concealed only on the picture line', function()
    local buf = open_picture(true)
    expect.equal(concealcursor_on(buf, PICTURE_ROW), 'nvc', 'on the picture')
    expect.equal(concealcursor_on(buf, 0), '', 'off the picture')
    image_placement_registry.clear(buf)
  end)

  spec.it('leaves a picture that conceals nothing alone', function()
    local buf = open_picture(nil)
    expect.equal(concealcursor_on(buf, PICTURE_ROW), '', 'unchanged')
    image_placement_registry.clear(buf)
  end)

  spec.it('follows the source of a picture drawn on another row', function()
    local buf = buffer_factory.from_lines { 'a', '| ![cat](cat.png) |', 'b' }
    vim.wo.concealcursor = ''
    image_placement_registry.add(buf, {
      row = 0,
      col = 0,
      image_id = 1,
      hides_source = true,
      source = { row = PICTURE_ROW, start_col = 2, end_col = 17 },
    })
    expect.equal(concealcursor_on(buf, PICTURE_ROW), 'nvc', 'on the source')
    expect.equal(concealcursor_on(buf, 0), '', 'on the row it is drawn at')
    image_placement_registry.clear(buf)
  end)

  spec.it('puts the option back when the plugin lets go', function()
    local buf = open_picture(true)
    concealcursor_on(buf, PICTURE_ROW)
    picture_line_conceal.release(vim.api.nvim_get_current_win())
    expect.equal(vim.wo.concealcursor, '', 'restored')
    image_placement_registry.clear(buf)
  end)
end)
