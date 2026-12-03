local config_migration = require 'scaled_markdown.core.config.config_migration'

---@class checkbox_legacy_config
local legacy_config = {}

---@param user_config CheckboxConfigProps
---@return CheckboxConfigProps
function legacy_config.migrate(user_config)
  config_migration.move(user_config, 'checked_icon', { 'checked' }, 'icon')
  config_migration.move(user_config, 'unchecked_icon', { 'unchecked' }, 'icon')
  return user_config
end

return legacy_config
