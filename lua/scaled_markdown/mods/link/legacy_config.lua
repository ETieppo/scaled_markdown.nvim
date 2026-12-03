local config_migration = require 'scaled_markdown.core.config.config_migration'

---@class link_legacy_config
local legacy_config = {}

---@param user_config LinkConfigProps
---@return LinkConfigProps
function legacy_config.migrate(user_config)
  config_migration.move(user_config, 'autolink_icon', { 'autolink' }, 'icon')
  return user_config
end

return legacy_config
