local buffer_factory = require 'helpers.buffer_factory'
local config_store = require 'scaled_markdown.core.config.config_store'
local mod_registry = require 'scaled_markdown.core.registry.mod_registry'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local scaled_markdown = require 'scaled_markdown'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

local TEXT_ART_WAIT_MS = 10000
local MAX_SETTLE_ROUNDS = 6
---@type ConfigProps
local PLAIN_CONFIG = { renderer = 'plain' }
---@type RevealProps
local NO_REVEAL = {
  cursor_line = false,
  visual_selection = false,
}

---@class plugin_session
local plugin_session = {}

---@param config? ConfigProps
function plugin_session.start(config)
  scaled_markdown.setup(config or vim.deepcopy(PLAIN_CONFIG))
end

---@return string[]
function plugin_session.mod_names()
  ---@type string[]
  local names = {}
  for _, registered_mod in ipairs(mod_registry.list()) do
    names[#names + 1] = registered_mod.props.name
  end
  return names
end

---@param enabled_mod_names string[]
---@param config_by_mod_name? table<string, table<string, any>>
---@param base_config? ConfigProps
function plugin_session.start_with_mods(
  enabled_mod_names,
  config_by_mod_name,
  base_config
)
  plugin_session.start()
  ---@type table<string, boolean>
  local is_enabled_by_name = {}
  for _, name in ipairs(enabled_mod_names) do
    is_enabled_by_name[name] = true
  end
  ---@type table<string, ModConfigProps>
  local mods_config = {}
  for _, name in ipairs(plugin_session.mod_names()) do
    mods_config[name] = { enabled = is_enabled_by_name[name] == true }
  end
  for name, mod_config in pairs(config_by_mod_name or {}) do
    mods_config[name] = vim.tbl_extend('force', mods_config[name], mod_config)
  end
  ---@type ConfigProps
  local session_config = vim.tbl_extend(
    'force',
    { renderer = 'plain', reveal = NO_REVEAL, mods = mods_config },
    base_config or {}
  )
  plugin_session.start(session_config)
end

---@param mod_name string
---@param mod_config? table<string, any>
---@param base_config? ConfigProps
function plugin_session.start_with_only(mod_name, mod_config, base_config)
  plugin_session.start_with_mods(
    { mod_name },
    { [mod_name] = mod_config or {} },
    base_config
  )
end

---@param buf integer
function plugin_session.render(buf) render_pipeline.render(buf) end

---@param lines string[]
---@return integer
function plugin_session.render_lines(lines)
  local buf = buffer_factory.from_lines(lines)
  plugin_session.render(buf)
  return buf
end

---@param mod_name string
---@param lines string[]
---@param mod_config? table<string, any>
---@return integer
function plugin_session.render_only(mod_name, lines, mod_config)
  plugin_session.start_with_only(mod_name, mod_config)
  return plugin_session.render_lines(lines)
end

---@return boolean
function plugin_session.wait_for_text_art()
  return vim.wait(
    TEXT_ART_WAIT_MS,
    ---@return boolean
    function() return not text_art_service.has_pending() end
  )
end

---@param buf integer
---@return boolean
function plugin_session.render_until_settled(buf)
  for _ = 1, MAX_SETTLE_ROUNDS do
    plugin_session.render(buf)
    if not text_art_service.has_pending() then return true end
    plugin_session.wait_for_text_art()
  end
  return false
end

---@param mod_name string
---@return ModConfigProps
function plugin_session.mod_config(mod_name)
  return config_store.get_mod_config(mod_name)
end

return plugin_session
