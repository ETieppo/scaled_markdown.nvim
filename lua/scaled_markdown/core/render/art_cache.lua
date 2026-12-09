local command_lookup = require 'scaled_markdown.core.text_art.command_lookup'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_service = require 'scaled_markdown.core.image.image_service'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

---@class art_cache
local art_cache = {}

function art_cache.clear()
  text_art_service.clear_cache()
  image_service.clear_cache()
  generated_picture.clear_failures()
  command_lookup.clear()
end

return art_cache
