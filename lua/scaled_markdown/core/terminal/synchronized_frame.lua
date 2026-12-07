local START = '\27[?2026h'
local END = '\27[?2026l'
local SUSPEND_COMMAND = 'noautocmd set notermsync'
local RESUME_COMMAND = 'noautocmd set termsync'
local ATTRIBUTES_QUERY = '\27[c'
local ATTRIBUTES_PATTERN = '^\27%[%?[%d;]*c$'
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

local function flush() vim.api.nvim__redraw { flush = true } end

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
  flush()
  if not is_drawn then error(result, 0) end
end

function synchronized_frame.wait_until_shown()
  if not has_drawn then return end
  has_drawn = false
  local is_answered = false
  local autocmd_id = vim.api.nvim_create_autocmd('TermResponse', {
    callback = function(event)
      local sequence = event.data and event.data.sequence
      if type(sequence) == 'string' and sequence:match(ATTRIBUTES_PATTERN) then
        is_answered = true
      end
    end,
  })
  vim.api.nvim_ui_send(ATTRIBUTES_QUERY)
  flush()
  vim.wait(ANSWER_TIMEOUT_MS, function() return is_answered end, ANSWER_POLL_MS)
  pcall(vim.api.nvim_del_autocmd, autocmd_id)
end

return synchronized_frame
