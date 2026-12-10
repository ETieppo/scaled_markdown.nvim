local CREATE_PARENTS = 'p'
local RECURSIVE = 'rf'

---@class temporary_directory
local temporary_directory = {}

---@return string
function temporary_directory.create()
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, CREATE_PARENTS)
  return directory
end

---@param directory string
function temporary_directory.remove(directory)
  vim.fn.delete(directory, RECURSIVE)
end

return temporary_directory
