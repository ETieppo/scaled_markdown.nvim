local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'

local AUGROUP_NAME = CORE_CONSTANTS.AUGROUP_NAME .. 'FramePacer'
local ANSWER_TIMEOUT_MS = 5000
local SETTLE_TIMEOUT_MS = 1000
local SETTLE_POLL_MS = 2

---@class frame_pacer
local frame_pacer = {}

---@type number?
local asked_ms = nil
local is_held = false

---@return boolean
local function is_unanswered()
  return asked_ms ~= nil and vim.uv.now() - asked_ms < ANSWER_TIMEOUT_MS
end

---@return boolean
function frame_pacer.is_waiting()
  return is_held or vim.v.exiting ~= vim.NIL or is_unanswered()
end

---@param output string
function frame_pacer.send(output)
  if terminal_query.identity().has_sixel == nil then
    vim.api.nvim_ui_send(output)
    return
  end
  asked_ms = vim.uv.now()
  vim.api.nvim_ui_send(output .. terminal_query.PRIMARY_ATTRIBUTES_QUERY)
end

function frame_pacer.settle()
  if not is_unanswered() then return end
  is_held = true
  vim.wait(
    SETTLE_TIMEOUT_MS,
    function() return asked_ms == nil end,
    SETTLE_POLL_MS
  )
  is_held = false
end

function frame_pacer.start()
  asked_ms = nil
  local augroup_id = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true })
  vim.api.nvim_create_autocmd('TermResponse', {
    group = augroup_id,
    callback = function(event)
      local sequence = event.data and event.data.sequence
      if terminal_query.is_attributes_response(sequence) then asked_ms = nil end
    end,
  })
  vim.api.nvim_create_autocmd(
    'VimSuspend',
    { group = augroup_id, callback = frame_pacer.settle }
  )
end

return frame_pacer
