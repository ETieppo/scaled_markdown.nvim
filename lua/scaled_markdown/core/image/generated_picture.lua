local IMAGE_READER_ENUM = require 'scaled_markdown.core.enums.image_reader_enum'
local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local generation_queue = require 'scaled_markdown.core.image.generation_queue'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_source = require 'scaled_markdown.core.image.image_source'

local DEMAND_KEY_FORMAT = 'generated/%s/%s'

---@class GeneratedPictureRequestProps
---@field buf integer
---@field generator PictureGeneratorProps
---@field text string
---@field key_parts? string[]
---@field options? table<string, any>

---@class generated_picture
local generated_picture = {}

---@type table<string, boolean>
local pending_keys = {}
---@type table<string, string>
local failure_message_by_key = {}
---@type (fun())?
local ready_listener = nil

---@param request GeneratedPictureRequestProps
---@return string
local function build_key(request)
  ---@type string[]
  local parts =
    { request.generator.name, request.generator.version, request.text }
  vim.list_extend(parts, request.key_parts or {})
  return generated_cache.build_key(parts)
end

---@param request GeneratedPictureRequestProps
---@param key string
---@param demand_key string
local function start(request, key, demand_key)
  pending_keys[key] = true
  generation_queue.add(request.generator, {
    key = key,
    text = request.text,
    options = request.options or {},
    is_wanted = function() return image_demand.includes(demand_key) end,
    on_done = function(message)
      pending_keys[key] = nil
      failure_message_by_key[key] = message
      if ready_listener then ready_listener() end
    end,
  })
end

---@param request GeneratedPictureRequestProps
---@return ImageSourceProps|false|nil source
---@return string? failure_message
function generated_picture.request(request)
  local key = build_key(request)
  local demand_key = DEMAND_KEY_FORMAT:format(request.generator.name, key)
  image_demand.add(request.buf, demand_key)
  local path = generated_cache.path(request.generator.name, key)
  local version = image_source.version(path)
  if version then
    return { path = path, reader = IMAGE_READER_ENUM.PNG, version = version }
  end
  local failure_message = failure_message_by_key[key]
  if failure_message then return false, failure_message end
  if not pending_keys[key] then start(request, key, demand_key) end
  return nil
end

---@param listener fun()
function generated_picture.set_ready_listener(listener)
  ready_listener = listener
end

function generated_picture.clear_failures() failure_message_by_key = {} end

return generated_picture
