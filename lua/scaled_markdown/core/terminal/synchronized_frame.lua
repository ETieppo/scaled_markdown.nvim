local frame_pacer = require 'scaled_markdown.core.terminal.frame_pacer'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'

local START = '\27[?2026h'
local END = '\27[?2026l'
local SUSPEND_COMMAND = 'noautocmd set notermsync'
local RESUME_COMMAND = 'noautocmd set termsync'
local ANSWER_TIMEOUT_MS = 1000
local ANSWER_POLL_MS = 2

---@class synchronized_frame
local synchronized_frame = {}

local has_drawn = false

---@param output string
---@return string
function synchronized_frame.wrap(output) return START .. output .. END end

---@return boolean
local function is_exiting() return vim.v.exiting ~= vim.NIL end

function synchronized_frame.flush() vim.api.nvim__redraw { flush = true } end

---@param redraw fun()
---@param build_output fun(): string
function synchronized_frame.draw(redraw, build_output)
  if is_exiting() then return end
  has_drawn = true
  local is_synchronized_by_neovim = vim.o.termsync
  vim.api.nvim_ui_send(START)
  if is_synchronized_by_neovim then vim.cmd(SUSPEND_COMMAND) end
  local is_drawn, result = pcall(function()
    redraw()
    return build_output()
  end)
  vim.api.nvim_ui_send((is_drawn and result or '') .. END)
  if is_synchronized_by_neovim then vim.cmd(RESUME_COMMAND) end
  synchronized_frame.flush()
  if not is_drawn then error(result, 0) end
end

function synchronized_frame.wait_until_shown()
  if not has_drawn then return end
  has_drawn = false
  frame_pacer.settle()
  local is_answered = false
  local autocmd_id = vim.api.nvim_create_autocmd('TermResponse', {
    callback = function(event)
      local sequence = event.data and event.data.sequence
      is_answered = is_answered
        or terminal_query.is_attributes_response(sequence)
    end,
  })
  vim.api.nvim_ui_send(terminal_query.PRIMARY_ATTRIBUTES_QUERY)
  synchronized_frame.flush()
  vim.wait(ANSWER_TIMEOUT_MS, function() return is_answered end, ANSWER_POLL_MS)
  pcall(vim.api.nvim_del_autocmd, autocmd_id)
end

return synchronized_frame
