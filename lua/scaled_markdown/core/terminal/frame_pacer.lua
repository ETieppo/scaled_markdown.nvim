local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local neovim_process = require 'scaled_markdown.core.setup.neovim_process'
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
  return is_held or neovim_process.is_exiting() or is_unanswered()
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

---@param is_done fun(): boolean
function frame_pacer.hold_until(is_done)
  is_held = true
  vim.wait(SETTLE_TIMEOUT_MS, is_done, SETTLE_POLL_MS)
  is_held = false
end

function frame_pacer.settle()
  if not is_unanswered() then return end
  frame_pacer.hold_until(function() return asked_ms == nil end)
end

function frame_pacer.start()
  asked_ms = nil
  local augroup_id = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true })
  terminal_query.on_attributes_answer(function() asked_ms = nil end, augroup_id)
  vim.api.nvim_create_autocmd(
    'VimSuspend',
    { group = augroup_id, callback = frame_pacer.settle }
  )
end

return frame_pacer
