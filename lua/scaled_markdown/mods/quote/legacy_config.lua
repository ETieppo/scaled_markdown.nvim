---@class quote_legacy_config
local legacy_config = {}

---@param user_config QuoteConfigProps
---@return QuoteConfigProps
function legacy_config.migrate(user_config)
  ---@type table<string, CalloutProps>
  local callouts_by_type = user_config
  for callout_type, callout_props in pairs(user_config.callouts or {}) do
    local type_key = callout_type:upper()
    callouts_by_type[type_key] = vim.tbl_deep_extend(
      'force',
      callout_props,
      callouts_by_type[type_key] or {}
    )
  end
  user_config.callouts = nil
  return user_config
end

return legacy_config
