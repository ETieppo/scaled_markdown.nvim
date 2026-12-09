local fake_pictures = require 'helpers.fake_pictures'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_service = require 'scaled_markdown.core.image.image_service'
local stub = require 'harness.stub'

local PICTURE_WIDTH = 20
local PICTURE_HEIGHT = 20

---@class fake_inline_math
---@field COLUMNS integer
---@field COMMAND string
local fake_inline_math = { COLUMNS = 3, COMMAND = vim.v.progpath }

---@return GeneratedPictureRequestProps[]
function fake_inline_math.install()
  fake_pictures.install()
  ---@type GeneratedPictureRequestProps[]
  local requests = {}
  local path = vim.fn.tempname() .. '.png'
  generated_cache_folder.write_png(path, PICTURE_WIDTH, PICTURE_HEIGHT)
  stub.replace(
    generated_picture,
    'request',
    ---@param request GeneratedPictureRequestProps
    function(request)
      requests[#requests + 1] = request
      return { path = path, reader = 'png', version = '0' }
    end
  )
  stub.replace(
    image_service,
    'request',
    function()
      return vim.tbl_extend('force', fake_pictures.ART, {
        columns = fake_inline_math.COLUMNS,
        rows = 1,
      })
    end
  )
  return requests
end

return fake_inline_math
