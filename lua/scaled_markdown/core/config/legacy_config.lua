local config_migration = require 'scaled_markdown.core.config.config_migration'

---@type string[]
local VIDEOS_PATH = { 'videos' }
---@type table<string, string>
local VIDEO_KEY_BY_LEGACY_KEY = {
  ffmpeg = 'ffmpeg',
  video_frame_rate = 'frame_rate',
}

---@class legacy_config
local legacy_config = {}

---@param user_config table<string, any>
---@return table<string, any>
function legacy_config.migrate(user_config)
  local images, videos = user_config.images, user_config.videos
  if type(images) ~= 'table' then return user_config end
  if videos ~= nil and type(videos) ~= 'table' then return user_config end
  for legacy_key, key in pairs(VIDEO_KEY_BY_LEGACY_KEY) do
    config_migration.set_missing(
      user_config,
      VIDEOS_PATH,
      key,
      images[legacy_key]
    )
    images[legacy_key] = nil
  end
  return user_config
end

return legacy_config
