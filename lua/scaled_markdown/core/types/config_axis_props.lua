---@meta

---@class ConfigAxisProps
---@field keys? string[]
---@field pattern? string
---@field container? string

---@class ModConfigSchemaProps
---@field axes ConfigAxisProps[]
---@field migrate? fun(user_config: ModConfigProps): ModConfigProps
