local OUTPUT_FORMAT = 'png'
local BACKGROUND = 'transparent'

---@class MermaidRunFilesProps
---@field command string
---@field mermaid_config string
---@field puppeteer_config string
---@field scale integer

---@class mermaid_command
local mermaid_command = {}

---@param files MermaidRunFilesProps
---@param input string
---@param output string
---@return string[]
function mermaid_command.build_single(files, input, output)
  return {
    files.command,
    '-p',
    files.puppeteer_config,
    '-c',
    files.mermaid_config,
    '-i',
    input,
    '-o',
    output,
    '-b',
    BACKGROUND,
    '-s',
    tostring(files.scale),
    '-q',
  }
end

---@param files MermaidRunFilesProps
---@param input string
---@param output string
---@return string[]
function mermaid_command.build_batch(files, input, output)
  local command = mermaid_command.build_single(files, input, output)
  vim.list_extend(command, { '-e', OUTPUT_FORMAT })
  return command
end

return mermaid_command
