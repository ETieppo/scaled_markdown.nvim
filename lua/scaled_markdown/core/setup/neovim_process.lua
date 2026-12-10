---@class neovim_process
local neovim_process = {}

---@return boolean
function neovim_process.is_exiting() return vim.v.exiting ~= vim.NIL end

return neovim_process
