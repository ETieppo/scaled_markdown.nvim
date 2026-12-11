local CORE_CONSTANTS = require 'scaled_markdown.core.constants'

local CACHE_KIND = 'cache'

---@class plugin_cache_folder
local plugin_cache_folder = {}

---@param name string
---@return string
function plugin_cache_folder.path(name)
  return vim.fs.joinpath(
    vim.fn.stdpath(CACHE_KIND) --[[@as string]],
    CORE_CONSTANTS.PLUGIN_NAME,
    name
  )
end

return plugin_cache_folder
