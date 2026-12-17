local frame_pacer = require 'scaled_markdown.core.terminal.frame_pacer'
local neovim_process = require 'scaled_markdown.core.setup.neovim_process'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'

local START = '\27[?2026h'
local END = '\27[?2026l'
local SUSPEND_COMMAND = 'noautocmd set notermsync'
local RESUME_COMMAND = 'noautocmd set termsync'

---@class synchronized_frame
local synchronized_frame = {}

local has_drawn = false

---@param output string
---@return string
function synchronized_frame.wrap(output) return START .. output .. END end

---@param output string
---@return string
local function close(output)
  if tmux_client.is_inside() then return END .. output end
  return output .. END
end

function synchronized_frame.flush() vim.api.nvim__redraw { flush = true } end

---@param redraw fun()
---@param build_output fun(): string
function synchronized_frame.draw(redraw, build_output)
  if neovim_process.is_exiting() then return end
  has_drawn = true
  local is_synchronized_by_neovim = vim.o.termsync
  vim.api.nvim_ui_send(START)
  if is_synchronized_by_neovim then vim.cmd(SUSPEND_COMMAND) end
  local is_drawn, result = pcall(function()
    redraw()
    return build_output()
  end)
  vim.api.nvim_ui_send(close(is_drawn and result or ''))
  if is_synchronized_by_neovim then vim.cmd(RESUME_COMMAND) end
  synchronized_frame.flush()
  if not is_drawn then error(result, 0) end
end

function synchronized_frame.wait_until_shown()
  if not has_drawn then return end
  has_drawn = false
  frame_pacer.settle()
  local is_answered = false
  local autocmd_id = terminal_query.on_attributes_answer(
    function() is_answered = true end
  )
  vim.api.nvim_ui_send(terminal_query.PRIMARY_ATTRIBUTES_QUERY)
  synchronized_frame.flush()
  frame_pacer.hold_until(function() return is_answered end)
  pcall(vim.api.nvim_del_autocmd, autocmd_id)
end

return synchronized_frame
