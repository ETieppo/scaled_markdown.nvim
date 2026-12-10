local CORE_CONSTANTS = require 'scaled_markdown.core.constants'

local MESSAGE_FORMAT = '[%s] %s'

---@class plugin_notifier
local plugin_notifier = {}

---@param message string
---@param level integer
function plugin_notifier.notify(message, level)
  vim.notify(MESSAGE_FORMAT:format(CORE_CONSTANTS.PLUGIN_NAME, message), level)
end

return plugin_notifier
