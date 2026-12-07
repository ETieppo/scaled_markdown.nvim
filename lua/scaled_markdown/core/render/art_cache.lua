local image_service = require 'scaled_markdown.core.image.image_service'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

---@class art_cache
local art_cache = {}

function art_cache.clear()
  text_art_service.clear_cache()
  image_service.clear_cache()
end

return art_cache
