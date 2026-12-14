local file_reader = require 'scaled_markdown.core.file.file_reader'

local NETWORK_BLOCK_ARGUMENT = '--host-resolver-rules=MAP * ~NOTFOUND'
local UNREADABLE_FORMAT = 'cannot read puppeteer_config %s'
local INVALID_FORMAT = 'cannot parse puppeteer_config %s: %s'
local NOT_AN_OBJECT_FORMAT = 'puppeteer_config %s holds no JSON object'
local ARGUMENTS_KEY = 'args'

---@class puppeteer_config
---@field NETWORK_BLOCK_ARGUMENT string
local puppeteer_config = { NETWORK_BLOCK_ARGUMENT = NETWORK_BLOCK_ARGUMENT }

---@param path string
---@return table<string, any>? config
---@return string? message
local function read_user_config(path)
  local content = file_reader.read(vim.fs.normalize(path))
  if not content then return nil, UNREADABLE_FORMAT:format(path) end
  local ok, decoded = pcall(vim.json.decode, content)
  if not ok then return nil, INVALID_FORMAT:format(path, decoded) end
  if type(decoded) ~= 'table' or vim.islist(decoded) then
    return nil, NOT_AN_OBJECT_FORMAT:format(path)
  end
  return decoded, nil
end

---@param user_path? string
---@return string? encoded
---@return string? message
function puppeteer_config.encode(user_path)
  ---@type table<string, any>
  local config = {}
  if user_path then
    local user_config, message = read_user_config(user_path)
    if not user_config then return nil, message end
    config = user_config
  end
  local user_arguments = config[ARGUMENTS_KEY]
  ---@type string[]
  local arguments = type(user_arguments) == 'table'
      and vim.islist(user_arguments)
      and vim.list_extend({}, user_arguments)
    or {}
  arguments[#arguments + 1] = NETWORK_BLOCK_ARGUMENT
  config[ARGUMENTS_KEY] = arguments
  return vim.json.encode(config, { sort_keys = true }), nil
end

return puppeteer_config
