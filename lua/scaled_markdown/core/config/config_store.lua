local DEFAULT_CONFIG = require 'scaled_markdown.core.config.default_config'
local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local config_cascade = require 'scaled_markdown.core.config.config_cascade'

local MIN_VIDEO_FRAME_RATE = 1
local MAX_VIDEO_FRAME_RATE = 50
local DIAGRAM_NAME_FORMAT = 'diagrams.%s'
---@type ModConfigSchemaProps
local FLAT_CONFIG_SCHEMA = { axes = {} }

---@class config_store
local config_store = {}

---@type ConfigProps
local current_config = vim.deepcopy(DEFAULT_CONFIG)

---@param renderer any
---@return boolean
function config_store.is_valid_renderer(renderer)
  return vim.tbl_contains(vim.tbl_values(RENDERER_ENUM), renderer)
end

---@param protocol any
---@return boolean
local function is_valid_graphics_protocol(protocol)
  return vim.tbl_contains(vim.tbl_values(GRAPHICS_PROTOCOL_ENUM), protocol)
end

---@param max_width any
---@return boolean
local function is_valid_max_width(max_width)
  return max_width == nil
    or (
      type(max_width) == 'number'
      and max_width >= 1
      and math.floor(max_width) == max_width
    )
end

---@param frame_rate any
---@return boolean
local function is_valid_video_frame_rate(frame_rate)
  return type(frame_rate) == 'number'
    and frame_rate >= MIN_VIDEO_FRAME_RATE
    and frame_rate <= MAX_VIDEO_FRAME_RATE
end

---@param value any
---@return boolean
local function is_key(value)
  return value == false or (type(value) == 'string' and value ~= '')
end

---@param name string
---@param keys table<string, string|false>
---@param default_keys table<string, string|false>
local function validate_keys(name, keys, default_keys)
  vim.validate(name, keys, 'table')
  for key_name in pairs(default_keys) do
    vim.validate(
      name .. '.' .. key_name,
      keys[key_name],
      is_key,
      'a key or false'
    )
  end
end

---@param diagrams table<string, DiagramProps>
local function validate_diagrams(diagrams)
  vim.validate('diagrams', diagrams, 'table')
  for language, diagram in pairs(diagrams) do
    local name = DIAGRAM_NAME_FORMAT:format(tostring(language))
    vim.validate(name, diagram, 'table')
    vim.validate(name .. '.enabled', diagram.enabled, 'boolean', true)
    vim.validate(name .. '.command', diagram.command, 'string', true)
    vim.validate(
      name .. '.puppeteer_config',
      diagram.puppeteer_config,
      'string',
      true
    )
  end
end

---@param config ConfigProps
local function validate_config(config)
  vim.validate('enabled', config.enabled, 'boolean')
  vim.validate('file_types', config.file_types, 'table')
  vim.validate(
    'renderer',
    config.renderer,
    config_store.is_valid_renderer,
    'a RendererEnum value'
  )
  vim.validate(
    'max_width',
    config.max_width,
    is_valid_max_width,
    'a positive integer'
  )
  vim.validate('reveal', config.reveal, 'table')
  vim.validate('window_options', config.window_options, 'table')
  vim.validate('gradient', config.gradient, 'table')
  vim.validate('terminal', config.terminal, 'table')
  vim.validate('images', config.images, 'table')
  vim.validate('images.enabled', config.images.enabled, 'boolean')
  vim.validate('images.command', config.images.command, 'string')
  vim.validate('images.animate', config.images.animate, 'boolean')
  vim.validate('images.ffmpeg', config.images.ffmpeg, 'string')
  vim.validate(
    'images.video_frame_rate',
    config.images.video_frame_rate,
    is_valid_video_frame_rate,
    ('a number from %d to %d'):format(
      MIN_VIDEO_FRAME_RATE,
      MAX_VIDEO_FRAME_RATE
    )
  )
  vim.validate('images.smooth_scroll', config.images.smooth_scroll, 'boolean')
  validate_keys(
    'images.keys',
    config.images.keys --[[@as table<string, string|false>]],
    DEFAULT_CONFIG.images.keys --[[@as table<string, string|false>]]
  )
  validate_diagrams(config.diagrams --[[@as table<string, DiagramProps>]])
  vim.validate('links', config.links, 'table')
  validate_keys(
    'links.keys',
    config.links.keys --[[@as table<string, string|false>]],
    DEFAULT_CONFIG.links.keys --[[@as table<string, string|false>]]
  )
  vim.validate('mods', config.mods, 'table')
  vim.validate(
    'terminal.graphics_protocol',
    config.terminal.graphics_protocol,
    is_valid_graphics_protocol,
    'a GraphicsProtocolEnum value'
  )
end

---@param default_config ModConfigProps
---@param user_config ModConfigProps
---@param config_schema ModConfigSchemaProps
---@return ModConfigProps
local function merge_mod_config(default_config, user_config, config_schema)
  local migrated_user_config = config_schema.migrate
      and config_schema.migrate(vim.deepcopy(user_config))
    or user_config
  return config_cascade.resolve(
    { default_config, migrated_user_config },
    config_schema.axes
  )
end

---@param user_config? ConfigProps
---@param mod_default_configs table<string, ModConfigProps>
---@param mod_config_schemas? table<string, ModConfigSchemaProps>
---@return ConfigProps
function config_store.setup(
  user_config,
  mod_default_configs,
  mod_config_schemas
)
  local merged_config = vim.tbl_deep_extend(
    'force',
    vim.deepcopy(DEFAULT_CONFIG),
    user_config or {}
  )

  for mod_name, mod_default_config in pairs(mod_default_configs) do
    ---@type ModConfigProps
    local mod_user_config = merged_config.mods[mod_name] or {}
    local mod_base_config =
      vim.tbl_extend('force', { enabled = true }, mod_default_config)
    merged_config.mods[mod_name] = merge_mod_config(
      mod_base_config,
      mod_user_config,
      (mod_config_schemas or {})[mod_name] or FLAT_CONFIG_SCHEMA
    )
  end

  validate_config(merged_config)
  current_config = merged_config
  return current_config
end

---@return ConfigProps
function config_store.get() return current_config end

---@param mod_name string
---@return ModConfigProps
function config_store.get_mod_config(mod_name)
  return current_config.mods[mod_name] or { enabled = true }
end

---@param renderer RendererEnum
function config_store.set_renderer(renderer)
  vim.validate(
    'renderer',
    renderer,
    config_store.is_valid_renderer,
    'a RendererEnum value'
  )
  current_config.renderer = renderer
end

return config_store
