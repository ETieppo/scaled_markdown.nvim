local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local stub = require 'harness.stub'

---@class fake_pictures
---@field ART ImageArtProps
local fake_pictures = {
  ART = {
    positioned_image_id = 7,
    columns = 10,
    rows = 4,
    byte_count = 0,
    width = 100,
    height = 80,
  },
}

---@return ImageRequestProps[]
function fake_pictures.install()
  ---@type ImageRequestProps[]
  local requests = {}
  stub.replace(image_service, 'is_available', function() return true end)
  stub.replace(
    image_source,
    'resolve',
    ---@param src string
    function(_, src) return { path = src, reader = 'png', version = '0' } end
  )
  stub.replace(
    image_service,
    'request',
    ---@param request ImageRequestProps
    function(request)
      requests[#requests + 1] = request
      return fake_pictures.ART
    end
  )
  return requests
end

return fake_pictures
