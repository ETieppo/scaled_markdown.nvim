local magick_limits = require 'scaled_markdown.core.image.magick_limits'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

---@class conversion_process
local conversion_process = {}

---@param command string[]
---@param on_exit fun(result: vim.SystemCompleted)
function conversion_process.run(command, on_exit)
  process_runner.run_async(
    command,
    { text = false, timeout = magick_limits.TIMEOUT_MS },
    vim.schedule_wrap(on_exit)
  )
end

---@param commands string[][]
---@param on_exit fun(command: string[], result: vim.SystemCompleted)
function conversion_process.run_all(commands, on_exit)
  local command = table.remove(commands, 1) --[[@as string[] ]]
  conversion_process.run(command, function(result)
    if result.code == 0 and #commands > 0 then
      conversion_process.run_all(commands, on_exit)
    else
      on_exit(command, result)
    end
  end)
end

return conversion_process
