local level_config = require 'scaled_markdown.mods.heading.level_config'
local plugin_session = require 'helpers.plugin_session'
local style_resolver = require 'scaled_markdown.mods.heading.style_resolver'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

local MAX_REQUEST_ROUNDS = 6
local HEADING_MOD_NAME = 'heading'

---@class heading_art
local heading_art = {}

---@param text string
---@param level integer
---@param width integer
---@return TextArtProps?
function heading_art.request(text, level, width)
  local heading_config = plugin_session.mod_config(HEADING_MOD_NAME) --[[@as HeadingConfigProps]]
  local style_by_renderer =
    style_resolver.resolve(level_config.resolve(heading_config, level))
  for _ = 1, MAX_REQUEST_ROUNDS do
    local text_art_dto =
      text_art_service.request(text, style_by_renderer, width)
    if text_art_dto then return text_art_dto end
    if not text_art_service.has_pending() then return nil end
    plugin_session.wait_for_text_art()
  end
  return nil
end

return heading_art
