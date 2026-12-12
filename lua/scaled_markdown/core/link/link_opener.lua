local LINK_TARGET_KIND_ENUM =
  require 'scaled_markdown.core.enums.link_target_kind_enum'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local heading_anchor = require 'scaled_markdown.core.link.heading_anchor'
local link_target = require 'scaled_markdown.core.link.link_target'
local plugin_notifier =
  require 'scaled_markdown.core.notification.plugin_notifier'

local SNIFF_BYTES = 8000
local NUL_BYTE = '\0'
local MISSING_FILE_MESSAGE = 'No file at %s'
local MISSING_ANCHOR_MESSAGE = 'No heading for #%s'
local OPEN_FAILED_MESSAGE = 'Could not open %s: %s'

---@class link_opener
local link_opener = {}

---@param path string
---@return boolean
local function is_binary(path)
  local head = file_reader.read_prefix(path, SNIFF_BYTES) or ''
  return head:find(NUL_BYTE, 1, true) ~= nil
end

---@param location string
function link_opener.open_externally(location)
  local _, error_message = vim.ui.open(location)
  if error_message then
    plugin_notifier.notify(
      OPEN_FAILED_MESSAGE:format(location, error_message),
      vim.log.levels.WARN
    )
  end
end

---@param buf integer
---@param anchor string
local function jump_to_anchor(buf, anchor)
  local row = heading_anchor.find_row(buf, anchor)
  if not row then
    plugin_notifier.notify(
      MISSING_ANCHOR_MESSAGE:format(anchor),
      vim.log.levels.WARN
    )
    return
  end
  vim.cmd.normal { "m'", bang = true }
  vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
  vim.cmd.normal { 'zv', bang = true }
end

---@param target LinkTargetProps
local function open_file(target)
  local path = target.location
  if not vim.uv.fs_stat(path) then
    plugin_notifier.notify(
      MISSING_FILE_MESSAGE:format(path),
      vim.log.levels.WARN
    )
    return
  end
  if is_binary(path) then
    link_opener.open_externally(path)
    return
  end
  vim.cmd.edit(vim.fn.fnameescape(path))
  if target.anchor then
    jump_to_anchor(vim.api.nvim_get_current_buf(), target.anchor)
  end
end

---@param buf integer
---@param destination string
function link_opener.follow(buf, destination)
  local target = link_target.resolve(buf, destination)
  if not target then return end
  if target.kind == LINK_TARGET_KIND_ENUM.EXTERNAL then
    link_opener.open_externally(target.location)
  elseif target.kind == LINK_TARGET_KIND_ENUM.ANCHOR then
    jump_to_anchor(buf, target.anchor --[[@as string]])
  else
    open_file(target)
  end
end

return link_opener
