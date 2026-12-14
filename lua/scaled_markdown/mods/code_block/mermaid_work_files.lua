local file_writer = require 'scaled_markdown.core.file.file_writer'
local puppeteer_config =
  require 'scaled_markdown.mods.code_block.puppeteer_config'

local MERMAID_CONFIG_FORMAT = 'mermaid-%d.json'
local PUPPETEER_CONFIG_FORMAT = 'puppeteer-%d.json'
local UNWRITABLE_FORMAT = 'cannot write %s'

---@class MermaidOptionsProps
---@field command string
---@field puppeteer_config? string
---@field mermaid_config string
---@field scale integer

---@class mermaid_work_files
local mermaid_work_files = {}

---@param path string
---@param content string
---@return string? message
function mermaid_work_files.write(path, content)
  if file_writer.write(path, content) then return nil end
  return UNWRITABLE_FORMAT:format(path)
end

---@param options MermaidOptionsProps
---@param folder string
---@param group_index integer
---@return MermaidRunFilesProps? files
---@return string? message
function mermaid_work_files.write_configs(options, folder, group_index)
  local puppeteer, message = puppeteer_config.encode(options.puppeteer_config)
  if not puppeteer then return nil, message end
  ---@type MermaidRunFilesProps
  local files = {
    command = options.command,
    mermaid_config = vim.fs.joinpath(
      folder,
      MERMAID_CONFIG_FORMAT:format(group_index)
    ),
    puppeteer_config = vim.fs.joinpath(
      folder,
      PUPPETEER_CONFIG_FORMAT:format(group_index)
    ),
    scale = options.scale,
  }
  local write_message = mermaid_work_files.write(
    files.mermaid_config,
    options.mermaid_config
  ) or mermaid_work_files.write(files.puppeteer_config, puppeteer)
  if write_message then return nil, write_message end
  return files, nil
end

return mermaid_work_files
