local INLAY_PICTURE_GENERATOR =
  require 'scaled_markdown.core.image.inlay_picture_generator'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_source = require 'scaled_markdown.core.image.image_source'
local inlay_picture_size =
  require 'scaled_markdown.core.image.inlay_picture_size'
local natural_size = require 'scaled_markdown.core.image.natural_size'
local picture_request = require 'scaled_markdown.core.image.picture_request'

---@class ImageSpanProps
---@field start_col integer
---@field end_col integer
---@field label string
---@field chunks [string, string][]
---@field src? string
---@field width? string
---@field height? string

---@class image_span
local image_span = {}

---@param buf integer
---@param image ImageSpanProps
---@param options InlinePictureOptionsProps
---@return InlayPictureJobOptionsProps?
local function resolve_job(buf, image, options)
  if not options.css_font_size then return nil end
  local source = picture_request.watch_source(buf, image.src)
  if not source or image_source.is_video(source.path) then return nil end
  local natural_width, natural_height = natural_size.read(source)
  if not natural_width or not natural_height then return nil end
  local width, height =
    inlay_picture_size.resolve(natural_width, natural_height, image, options)
  if not width or not height then return nil end
  return {
    source = source,
    width = width,
    height = height,
    depth = options.font_size * options.strut_depth,
  }
end

---@param buf integer
---@param image ImageSpanProps
---@param options? InlinePictureOptionsProps
---@return ImageSourceProps|false|nil
local function request_picture(buf, image, options)
  local job = options and resolve_job(buf, image, options)
  if not job then return nil end
  local source = job.source
  local picture, failure_message = generated_picture.request {
    buf = buf,
    generator = INLAY_PICTURE_GENERATOR,
    text = source.path,
    key_parts = {
      source.version,
      tostring(job.width),
      tostring(job.height),
      tostring(job.depth),
    },
    options = job,
  }
  if failure_message then
    conversion_warning.report(
      source.path,
      conversion_warning.KEEPS_LABEL_OUTCOME,
      failure_message
    )
  end
  return picture
end

---@param buf integer
---@param image ImageSpanProps
---@return InlineSpanProps
function image_span.build(buf, image)
  local start_index, end_index = image.start_col + 1, image.end_col
  if image_source.is_for_other_theme(image.src) then
    return {
      start_index = start_index,
      end_index = end_index,
      text = '',
      chunks = {},
    }
  end
  return {
    start_index = start_index,
    end_index = end_index,
    text = image.label,
    chunks = image.chunks,
    keeps_picture_colors = true,
    picture = { src = image.src, width = image.width, height = image.height },
    can_draw_picture = function(options)
      return resolve_job(buf, image, options) ~= nil
    end,
    request_picture = function(options)
      return request_picture(buf, image, options)
    end,
  }
end

return image_span
