local CORE_CONSTANTS = require 'scaled_markdown.core.constants'

local NAMESPACE_NAME = CORE_CONSTANTS.NAMESPACE_NAME .. '_diagnostics'

---@class render_diagnostics
local render_diagnostics = {}

local namespace_id = vim.api.nvim_create_namespace(NAMESPACE_NAME)
---@type table<integer, vim.Diagnostic.Set[]>
local collected_by_buffer = {}
---@type table<integer, string>
local shown_by_buffer = {}

---@return integer
function render_diagnostics.namespace_id() return namespace_id end

---@param buf integer
function render_diagnostics.begin_render(buf) collected_by_buffer[buf] = {} end

---@param buf integer
---@param row integer
---@param col integer
---@param message string
function render_diagnostics.add(buf, row, col, message)
  local collected = collected_by_buffer[buf] or {}
  collected[#collected + 1] = {
    lnum = row,
    col = col,
    message = message,
    severity = vim.diagnostic.severity.ERROR,
    source = CORE_CONSTANTS.PLUGIN_NAME,
  }
  collected_by_buffer[buf] = collected
end

---@param buf integer
function render_diagnostics.commit(buf)
  local collected = collected_by_buffer[buf] or {}
  local encoded = vim.json.encode(collected)
  if shown_by_buffer[buf] == encoded then return end
  shown_by_buffer[buf] = encoded
  vim.diagnostic.set(namespace_id, buf, collected)
end

---@param buf integer
function render_diagnostics.clear(buf)
  collected_by_buffer[buf] = nil
  if not shown_by_buffer[buf] then return end
  shown_by_buffer[buf] = nil
  if vim.api.nvim_buf_is_valid(buf) then
    vim.diagnostic.reset(namespace_id, buf)
  end
end

return render_diagnostics
