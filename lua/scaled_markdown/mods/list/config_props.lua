---@meta

---@class ListLevelProps: ColorProps
---@field enabled? boolean
---@field icon? string

---@class ListConfigProps: ModConfigProps, ListLevelProps
---@field l1? ListLevelProps
---@field l2? ListLevelProps
---@field l3? ListLevelProps
---@field l4? ListLevelProps
---@field bullets? string[]
