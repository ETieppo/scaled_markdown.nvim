local LINK_TARGET_KIND_ENUM =
  require 'scaled_markdown.core.enums.link_target_kind_enum'

local SCHEME_PATTERN = '^%a[%w+.%-]*:'
local ANCHOR_PREFIX = '#'
local PATH_AND_ANCHOR_PATTERN = '^([^#?]*)[^#]*#?(.*)$'
local ROOT_PREFIX = '/'
local REPOSITORY_MARKER = '.git'

---@class LinkTargetProps
---@field kind LinkTargetKindEnum
---@field location string
---@field anchor? string

---@class link_target
local link_target = {}

---@param buf integer
---@param path string
---@return string
local function resolve_path(buf, path)
  local document_folder = vim.fs.dirname(vim.api.nvim_buf_get_name(buf))
  if vim.startswith(path, ROOT_PREFIX) then
    local root = vim.fs.root(buf, REPOSITORY_MARKER)
    if root then return vim.fs.joinpath(root, path) end
    return path
  end
  return vim.fs.normalize(vim.fs.joinpath(document_folder, path))
end

---@param anchor string
---@return string?
local function non_empty(anchor) return anchor ~= '' and anchor or nil end

---@param buf integer
---@param destination string
---@return LinkTargetProps?
function link_target.resolve(buf, destination)
  local trimmed = vim.trim(destination)
  if trimmed == '' then return nil end
  if trimmed:match(SCHEME_PATTERN) then
    return { kind = LINK_TARGET_KIND_ENUM.EXTERNAL, location = trimmed }
  end
  if vim.startswith(trimmed, ANCHOR_PREFIX) then
    return {
      kind = LINK_TARGET_KIND_ENUM.ANCHOR,
      location = vim.api.nvim_buf_get_name(buf),
      anchor = trimmed:sub(#ANCHOR_PREFIX + 1),
    }
  end
  local path, anchor = trimmed:match(PATH_AND_ANCHOR_PATTERN)
  return {
    kind = LINK_TARGET_KIND_ENUM.FILE,
    location = resolve_path(buf, vim.uri_decode(path)),
    anchor = non_empty(anchor),
  }
end

return link_target
