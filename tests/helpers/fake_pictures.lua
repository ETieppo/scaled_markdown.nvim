local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local stub = require 'harness.stub'

---@class fake_pictures
---@field ART ImageArtProps
---@field MOVING_REQUEST ImageRequestProps
---@field is_prepared boolean
local fake_pictures = {
  is_prepared = true,
  ART = {
    positioned_image_id = 7,
    columns = 10,
    rows = 4,
    byte_count = 0,
    width = 100,
    height = 80,
  },
  MOVING_REQUEST = {
    source = { path = '/cat.gif', reader = 'gif', version = '1' },
    max_columns = 20,
    max_rows = 20,
    motion = { autoplay = true, loop = true },
  },
}

---@return ImageRequestProps[] requests
---@return ImageRequestProps[] prepared_requests
function fake_pictures.install()
  fake_pictures.is_prepared = true
  ---@type ImageRequestProps[]
  local requests = {}
  ---@type ImageRequestProps[]
  local prepared_requests = {}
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
  stub.replace(
    image_service,
    'prepare',
    ---@param request ImageRequestProps
    function(request)
      prepared_requests[#prepared_requests + 1] = request
      return fake_pictures.is_prepared
    end
  )
  return requests, prepared_requests
end

return fake_pictures
