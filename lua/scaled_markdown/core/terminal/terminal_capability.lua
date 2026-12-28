local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local TERM_PROGRAM_ENUM = require 'scaled_markdown.core.enums.term_program_enum'
local TERMINAL_NAME_ENUM =
  require 'scaled_markdown.core.enums.terminal_name_enum'
local VIDEO_FORMAT_ENUM = require 'scaled_markdown.core.enums.video_format_enum'
local config_store = require 'scaled_markdown.core.config.config_store'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'

---@type table<string, boolean>
local PLACEHOLDER_TERM_PROGRAMS =
  { [TERM_PROGRAM_ENUM.GHOSTTY] = true, [TERM_PROGRAM_ENUM.KITTY] = true }
---@type string[]
local PLACEHOLDER_TERMINAL_PATTERNS =
  { TERMINAL_NAME_ENUM.KITTY, TERMINAL_NAME_ENUM.GHOSTTY }
---@type integer[]
local MINIMUM_KITTY_PLACEHOLDER_VERSION = { 0, 28, 0 }
---@type integer[]
local MINIMUM_GHOSTTY_FRAMES_VERSION = { 1, 4, 0 }
local VERSION_NUMBER_PATTERN = '%d+'
local TRUE_COLOR_FEATURE = 'RGB'
local SIXEL_FEATURE = 'sixel'
local NO_TRUE_COLOR_REASON = 'termguicolors is off'
local NO_UI_REASON = 'no UI is attached'
local DISABLED_REASON = 'terminal.graphics_protocol is none'
local UNKNOWN_TERMINAL_REASON =
  'terminal reports neither kitty unicode placeholders nor sixel'
local OLD_KITTY_REASON = 'kitty %s is older than 0.28 (no unicode placeholders)'
local TMUX_UNREACHABLE_REASON = 'tmux client could not be queried'
local TMUX_UNKNOWN_CLIENT_REASON =
  'tmux client terminal (%s) has neither kitty unicode placeholders nor sixel'
local TMUX_NO_SIXEL_SUPPORT_REASON =
  'tmux client terminal (%s) has sixel but tmux was built without sixel support'
local TMUX_NO_RGB_REASON =
  "tmux client has no RGB feature; add it with terminal-features (e.g. set -as terminal-features ',xterm*:RGB')"
local TMUX_NO_PASSTHROUGH_REASON =
  'tmux allow-passthrough is off and terminal.allow_tmux_passthrough is false'

---@class terminal_capability
local terminal_capability = {}

---@return TerminalProps
local function read_terminal_config()
  return config_store.get().terminal --[[@as TerminalProps]]
end

---@return GraphicsProtocolEnum
local function read_configured_protocol()
  return read_terminal_config().graphics_protocol or GRAPHICS_PROTOCOL_ENUM.AUTO
end

---@param text string
---@return boolean
local function matches_placeholder_terminal(text)
  local lowered_text = text:lower()
  for _, pattern in ipairs(PLACEHOLDER_TERMINAL_PATTERNS) do
    if lowered_text:find(pattern, 1, true) then return true end
  end
  return false
end

---@param version string
---@param minimum_version integer[]
---@return boolean
local function is_version_at_least(version, minimum_version)
  ---@type integer[]
  local numbers = {}
  for number in version:gmatch(VERSION_NUMBER_PATTERN) do
    numbers[#numbers + 1] = math.floor(tonumber(number) --[[@as number]])
  end
  for index, minimum in ipairs(minimum_version) do
    local number = numbers[index] or 0
    if number ~= minimum then return number > minimum end
  end
  return true
end

---@return boolean
local function matches_placeholder_environment()
  if
    vim.env.KITTY_WINDOW_ID
    or PLACEHOLDER_TERM_PROGRAMS[vim.env.TERM_PROGRAM or '']
  then
    return true
  end
  return matches_placeholder_terminal(vim.env.TERM or '')
end

---@param protocol GraphicsProtocolEnum
---@param is_inside_tmux boolean
---@param unsupported_reason? string
---@return TerminalCapabilityProps
local function build_capability(
  protocol,
  is_inside_tmux,
  unsupported_reason
)
  return {
    protocol = protocol,
    is_inside_tmux = is_inside_tmux,
    unsupported_reason = unsupported_reason,
  }
end

---@param client_props TmuxClientProps
---@return boolean
local function is_placeholder_client(client_props)
  return matches_placeholder_terminal(client_props.term_name)
    or matches_placeholder_terminal(client_props.term_type)
end

---@param client_props TmuxClientProps
---@return GraphicsProtocolEnum, string?
local function detect_tmux_placeholder_protocol(client_props)
  if not client_props.features[TRUE_COLOR_FEATURE] then
    return GRAPHICS_PROTOCOL_ENUM.NONE, TMUX_NO_RGB_REASON
  end
  if
    not tmux_client.ensure_passthrough(
      read_terminal_config().allow_tmux_passthrough == true
    )
  then
    return GRAPHICS_PROTOCOL_ENUM.NONE, TMUX_NO_PASSTHROUGH_REASON
  end
  return GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
end

---@return GraphicsProtocolEnum, string?
local function detect_tmux_protocol()
  local client_props = tmux_client.probe()
  if not client_props then
    return GRAPHICS_PROTOCOL_ENUM.NONE, TMUX_UNREACHABLE_REASON
  end
  if is_placeholder_client(client_props) then
    return detect_tmux_placeholder_protocol(client_props)
  end
  if not client_props.features[SIXEL_FEATURE] then
    return GRAPHICS_PROTOCOL_ENUM.NONE,
      TMUX_UNKNOWN_CLIENT_REASON:format(client_props.term_name)
  end
  if
    not client_props.has_sixel_support
    and not terminal_query.identity().has_sixel
  then
    return GRAPHICS_PROTOCOL_ENUM.NONE,
      TMUX_NO_SIXEL_SUPPORT_REASON:format(client_props.term_name)
  end
  return GRAPHICS_PROTOCOL_ENUM.SIXEL
end

---@return GraphicsProtocolEnum, string?
local function detect_direct_protocol()
  local identity = terminal_query.identity()
  if identity.name then
    if identity.name == TERMINAL_NAME_ENUM.KITTY and identity.version then
      if
        not is_version_at_least(
          identity.version,
          MINIMUM_KITTY_PLACEHOLDER_VERSION
        )
      then
        if identity.has_sixel then return GRAPHICS_PROTOCOL_ENUM.SIXEL end
        return GRAPHICS_PROTOCOL_ENUM.NONE,
          OLD_KITTY_REASON:format(identity.version)
      end
    end
    if matches_placeholder_terminal(identity.name) then
      return GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    end
  elseif matches_placeholder_environment() then
    return GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
  end
  if identity.has_sixel then return GRAPHICS_PROTOCOL_ENUM.SIXEL end
  return GRAPHICS_PROTOCOL_ENUM.NONE, UNKNOWN_TERMINAL_REASON
end

---@param is_inside_tmux boolean
---@return TerminalCapabilityProps
local function detect_automatically(is_inside_tmux)
  local protocol, unsupported_reason
  if is_inside_tmux then
    protocol, unsupported_reason = detect_tmux_protocol()
  else
    protocol, unsupported_reason = detect_direct_protocol()
  end
  return build_capability(protocol, is_inside_tmux, unsupported_reason)
end

---@return TerminalCapabilityProps
function terminal_capability.detect()
  local is_inside_tmux = tmux_client.is_inside()
  local configured_protocol = read_configured_protocol()
  if configured_protocol == GRAPHICS_PROTOCOL_ENUM.NONE then
    return build_capability(
      GRAPHICS_PROTOCOL_ENUM.NONE,
      is_inside_tmux,
      DISABLED_REASON
    )
  end
  if not vim.o.termguicolors then
    return build_capability(
      GRAPHICS_PROTOCOL_ENUM.NONE,
      is_inside_tmux,
      NO_TRUE_COLOR_REASON
    )
  end
  if #vim.api.nvim_list_uis() == 0 then
    return build_capability(
      GRAPHICS_PROTOCOL_ENUM.NONE,
      is_inside_tmux,
      NO_UI_REASON
    )
  end
  if configured_protocol ~= GRAPHICS_PROTOCOL_ENUM.AUTO then
    return build_capability(configured_protocol, is_inside_tmux)
  end
  return detect_automatically(is_inside_tmux)
end

---@return GraphicsProtocolEnum
function terminal_capability.protocol()
  return terminal_capability.detect().protocol
end

---@return boolean
function terminal_capability.is_detecting()
  if read_configured_protocol() ~= GRAPHICS_PROTOCOL_ENUM.AUTO then
    return false
  end
  return vim.o.termguicolors
    and terminal_query.is_awaiting_answer()
    and terminal_capability.protocol() == GRAPHICS_PROTOCOL_ENUM.NONE
end

---@param protocol GraphicsProtocolEnum
---@return boolean
local function allows_jpeg(protocol)
  if protocol == GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER then
    return config_store.get().videos.format == VIDEO_FORMAT_ENUM.JPEG
  end
  return protocol == GRAPHICS_PROTOCOL_ENUM.SIXEL
    and read_configured_protocol() == GRAPHICS_PROTOCOL_ENUM.AUTO
end

---@return boolean
function terminal_capability.shows_jpeg()
  local capability = terminal_capability.detect()
  return allows_jpeg(capability.protocol)
    and not capability.is_inside_tmux
    and terminal_query.identity().name == TERMINAL_NAME_ENUM.WEZTERM
end

---@return boolean
function terminal_capability.edits_frames()
  local capability = terminal_capability.detect()
  if
    capability.protocol ~= GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    or capability.is_inside_tmux
  then
    return false
  end
  local identity = terminal_query.identity()
  return identity.name ~= TERMINAL_NAME_ENUM.GHOSTTY
    or is_version_at_least(
      identity.version or '',
      MINIMUM_GHOSTTY_FRAMES_VERSION
    )
end

---@return boolean
function terminal_capability.keeps_pictures_still()
  return terminal_capability.protocol()
      == GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    and not terminal_capability.edits_frames()
end

return terminal_capability
