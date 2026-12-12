local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local color_math = require 'scaled_markdown.core.highlight.color_math'

local PRIMARY_ATTRIBUTES_QUERY = '\27[c'
local VERSION_QUERY = '\27[>0q'
local BACKGROUND_QUERY = '\27]11;?\7'
local PRIMARY_ATTRIBUTES_PATTERN = '^\27%[%?([%d;]*)c$'
local VERSION_PATTERN = '^\27P>|(.-)\27?\\?$'
local BACKGROUND_PATTERN = '^\27%]11;rgba?:(%x+)/(%x+)/(%x+)'
local MAX_CHANNEL_DIGITS = 4
local HEX_BASE = 16
---@type string[]
local NAME_AND_VERSION_PATTERNS =
  { '^([%w%-_]+)%(([^)]*)%)', '^([%w%-_]+)%s+(%S+)' }
local SIXEL_ATTRIBUTE = '4'
local ATTRIBUTE_SEPARATOR = ';'
local AUGROUP_NAME = CORE_CONSTANTS.AUGROUP_NAME .. 'TerminalQuery'
local TERM_RESPONSE_EVENT = 'TermResponse'
local ANSWER_TIMEOUT_MS = 1000

---@class terminal_query
local terminal_query = { PRIMARY_ATTRIBUTES_QUERY = PRIMARY_ATTRIBUTES_QUERY }

---@type TerminalIdentityProps
local identity = {}
---@type (fun())?
local change_listener = nil
local is_awaiting_answer = false

---@param attributes string
---@return boolean
local function contains_sixel_attribute(attributes)
  for _, attribute in
    ipairs(vim.split(attributes, ATTRIBUTE_SEPARATOR, { plain = true }))
  do
    if attribute == SIXEL_ATTRIBUTE then return true end
  end
  return false
end

---@param version_text string
---@return string, string?
local function split_name_and_version(version_text)
  for _, pattern in ipairs(NAME_AND_VERSION_PATTERNS) do
    local name, version = version_text:match(pattern)
    if name then return name:lower(), version end
  end
  return version_text:lower(), nil
end

---@param channel_text string
---@return integer?
local function parse_channel(channel_text)
  if #channel_text > MAX_CHANNEL_DIGITS then return nil end
  local channel_value = tonumber(channel_text, HEX_BASE) --[[@as number]]
  local channel_max = HEX_BASE ^ #channel_text - 1
  return number_rounding.round(
    channel_value / channel_max * color_math.MAX_CHANNEL_VALUE
  )
end

---@param sequence string
---@return string?
local function parse_background_color(sequence)
  local red_text, green_text, blue_text = sequence:match(BACKGROUND_PATTERN)
  if not red_text then return nil end
  local red = parse_channel(red_text)
  local green = parse_channel(green_text)
  local blue = parse_channel(blue_text)
  if not (red and green and blue) then return nil end
  return color_math.rgb_to_hex { red, green, blue }
end

---@param event vim.api.keyset.create_autocmd.callback_args
---@return string?
local function read_sequence(event)
  local sequence = event.data and event.data.sequence
  return type(sequence) == 'string' and sequence or nil
end

---@param sequence any
---@return boolean
function terminal_query.is_attributes_response(sequence)
  return type(sequence) == 'string'
    and sequence:match(PRIMARY_ATTRIBUTES_PATTERN) ~= nil
end

---@param sequence string
---@return boolean
function terminal_query.handle_response(sequence)
  local background_color = parse_background_color(sequence)
  if background_color then
    if identity.background_color == background_color then return false end
    identity.background_color = background_color
    return true
  end
  local attributes = sequence:match(PRIMARY_ATTRIBUTES_PATTERN)
  if attributes then
    is_awaiting_answer = false
    local has_sixel = contains_sixel_attribute(attributes)
    if identity.has_sixel == has_sixel then return false end
    identity.has_sixel = has_sixel
    return true
  end
  local version_text = sequence:match(VERSION_PATTERN)
  if version_text and version_text ~= '' then
    local name, version = split_name_and_version(version_text)
    if identity.name == name and identity.version == version then
      return false
    end
    identity.name, identity.version = name, version
    return true
  end
  return false
end

---@param on_answer fun()
---@param group? integer
---@return integer
function terminal_query.on_attributes_answer(on_answer, group)
  return vim.api.nvim_create_autocmd(TERM_RESPONSE_EVENT, {
    group = group,
    callback = function(event)
      if terminal_query.is_attributes_response(read_sequence(event)) then
        on_answer()
      end
    end,
  })
end

---@return boolean
function terminal_query.is_awaiting_answer() return is_awaiting_answer end

local function stop_awaiting_answer()
  if not is_awaiting_answer then return end
  is_awaiting_answer = false
  if change_listener then change_listener() end
end

---@return TerminalIdentityProps
function terminal_query.identity() return vim.deepcopy(identity) end

---@param on_change fun()
function terminal_query.start(on_change)
  change_listener = on_change
  local augroup_id = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true })
  vim.api.nvim_create_autocmd(TERM_RESPONSE_EVENT, {
    group = augroup_id,
    callback = function(event)
      local sequence = read_sequence(event)
      if
        sequence
        and terminal_query.handle_response(sequence)
        and change_listener
      then
        change_listener()
      end
    end,
  })
  if #vim.api.nvim_list_uis() == 0 then return end
  is_awaiting_answer = pcall(
    vim.api.nvim_ui_send,
    VERSION_QUERY .. BACKGROUND_QUERY .. PRIMARY_ATTRIBUTES_QUERY
  )
  if is_awaiting_answer then
    vim.defer_fn(stop_awaiting_answer, ANSWER_TIMEOUT_MS)
  end
end

function terminal_query.reset()
  identity = {}
  is_awaiting_answer = false
end

return terminal_query
