local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

---@class fake_drawing
local fake_drawing = {}

function fake_drawing.allow_pictures()
  stub.replace(magick_source, 'is_available', function() return true end)
end

function fake_drawing.allow_pictures_in_headings()
  fake_drawing.allow_pictures()
  stub.replace(graphics_renderer, 'is_available', function() return true end)
end

---@param read_protocol fun(): GraphicsProtocolEnum
function fake_drawing.use_protocol(read_protocol)
  stub.replace(terminal_capability, 'protocol', read_protocol)
end

return fake_drawing
