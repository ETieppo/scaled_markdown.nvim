---@meta

---@class ConfigAxisProps
---@field keys? string[]
---@field pattern? string
---@field container? string

---@class ModConfigSchemaProps
---@field axes ConfigAxisProps[]
---@field migrate? fun(user_config: ModConfigProps, root_user_config: ConfigProps): ModConfigProps
---@field validate? fun(mod_config: ModConfigProps)
