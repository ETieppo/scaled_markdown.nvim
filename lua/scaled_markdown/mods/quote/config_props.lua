---@meta

---@class CalloutProps: GradientPaletteProps
---@field enabled? boolean
---@field bar? string
---@field icon? string
---@field title? string
---@field color? string

---@class QuoteConfigProps: ModConfigProps, CalloutProps
---@field callouts? table<string, CalloutProps>
