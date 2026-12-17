local file_reader = require 'scaled_markdown.core.file.file_reader'

local NAME_TEMPLATE_FORMAT = '%s-%%04d.%s'
local NAME_PATTERN_FORMAT = '^%s%%-%%d+%%.%s$'

---@class numbered_files
local numbered_files = {}

---@param prefix string
---@param extension string
---@return NumberedFilesProps
function numbered_files.define(prefix, extension)
  return {
    name_template = NAME_TEMPLATE_FORMAT:format(prefix, extension),
    name_pattern = NAME_PATTERN_FORMAT:format(
      vim.pesc(prefix),
      vim.pesc(extension)
    ),
  }
end

---@param files NumberedFilesProps
---@param directory string
---@return string
function numbered_files.template_path(files, directory)
  return vim.fs.joinpath(directory, files.name_template)
end

---@param files NumberedFilesProps
---@param directory string
---@param index integer
---@return string
function numbered_files.path(files, directory, index)
  return vim.fs.joinpath(directory, files.name_template:format(index))
end

---@param files NumberedFilesProps
---@param directory string
---@return string[]
function numbered_files.list(files, directory)
  return file_reader.list_sorted(directory, files.name_pattern)
end

---@param files NumberedFilesProps
---@param directory string
---@return string[]
function numbered_files.read_all(files, directory)
  ---@type string[]
  local contents = {}
  for _, path in ipairs(numbered_files.list(files, directory)) do
    contents[#contents + 1] = file_reader.read(path) or ''
  end
  return contents
end

return numbered_files
