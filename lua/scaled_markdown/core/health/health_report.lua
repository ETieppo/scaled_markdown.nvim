local executable_health =
  require 'scaled_markdown.core.health.executable_health'
local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local config_store = require 'scaled_markdown.core.config.config_store'
local diagram_languages =
  require 'scaled_markdown.core.diagram.diagram_languages'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local mod_registry = require 'scaled_markdown.core.registry.mod_registry'
local neovim_version = require 'scaled_markdown.core.setup.neovim_version'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local toilet_renderer = require 'scaled_markdown.core.text_art.toilet_renderer'
local figlet_renderer = require 'scaled_markdown.core.text_art.figlet_renderer'
local typeface_renderer =
  require 'scaled_markdown.core.text_art.typeface_renderer'

local PICTURES_OFF_MESSAGE = 'pictures turned off (images.enabled = false)'
local PICTURES_NEED_SIXEL_FORMAT =
  'pictures need sixel, the graphics protocol here is %s: they show their label'
local CONVERTER_FOUND_FORMAT = "picture converter '%s' found"
local CONVERTER_MISSING_FORMAT =
  "picture converter '%s' not found: pictures show their label"
local CONVERTER_ADVICE = 'Install ImageMagick, or set images.command'
local VIDEO_READER_FOUND_FORMAT = "video reader '%s' found"
local VIDEO_READER_MISSING_FORMAT =
  "video reader '%s' not found: videos show their label"
local VIDEO_READER_ADVICE = 'Install ffmpeg, or set images.ffmpeg'
local DIAGRAMS_OFF_FORMAT =
  '%s diagrams turned off (diagrams.%s.enabled = false)'
local DIAGRAM_RENDERER_FOUND_FORMAT = "%s diagram renderer '%%s' found"
local DIAGRAM_RENDERER_MISSING_FORMAT =
  "%s diagram renderer '%%s' not found: %s blocks show their source"
---@type table<string, string>
local DIAGRAM_RENDERER_ADVICE_BY_LANGUAGE = {
  mermaid = 'Install mermaid-cli (npm install -g @mermaid-js/mermaid-cli), or set diagrams.mermaid.command',
}

---@type string[]
local REQUIRED_PARSERS = { 'markdown', 'markdown_inline' }
---@type table<RendererEnum, fun(): boolean>
local AVAILABILITY_BY_RENDERER = {
  [RENDERER_ENUM.GRAPHICS] = graphics_renderer.is_available,
  [RENDERER_ENUM.TYPEFACE] = typeface_renderer.is_available,
  [RENDERER_ENUM.TOILET] = toilet_renderer.is_available,
  [RENDERER_ENUM.FIGLET] = figlet_renderer.is_available,
}
---@type RendererEnum[]
local RENDERER_REPORT_ORDER = {
  RENDERER_ENUM.GRAPHICS,
  RENDERER_ENUM.TYPEFACE,
  RENDERER_ENUM.TOILET,
  RENDERER_ENUM.FIGLET,
}

---@class health_report
local health_report = {}

local function report_neovim_version()
  local requirement = ('neovim %s or newer'):format(
    neovim_version.MINIMUM_VERSION_TEXT
  )
  if neovim_version.is_supported() then
    vim.health.ok(requirement)
  else
    vim.health.error(requirement .. ' is required')
  end
end

local function report_parsers()
  for _, parser_name in ipairs(REQUIRED_PARSERS) do
    if vim.treesitter.language.add(parser_name) then
      vim.health.ok(("treesitter parser '%s' found"):format(parser_name))
    else
      vim.health.error(("treesitter parser '%s' missing"):format(parser_name))
    end
  end
end

local function report_renderers()
  vim.health.info(
    ('configured renderer: %s'):format(config_store.get().renderer)
  )
  for _, renderer in ipairs(RENDERER_REPORT_ORDER) do
    if AVAILABILITY_BY_RENDERER[renderer]() then
      vim.health.ok(("renderer '%s' available"):format(renderer))
    else
      vim.health.warn(("renderer '%s' unavailable"):format(renderer))
    end
  end
end

local function report_terminal()
  local capability = terminal_capability.detect()
  if capability.is_inside_tmux then vim.health.info 'running inside tmux' end
  if capability.protocol ~= GRAPHICS_PROTOCOL_ENUM.NONE then
    vim.health.ok(('graphics protocol: %s'):format(capability.protocol))
  else
    vim.health.warn(
      ('graphics unavailable: %s'):format(capability.unsupported_reason)
    )
  end
  local measured_size = terminal_cell_size.measure()
  local resolved_size = terminal_cell_size.resolve()
  if measured_size then
    vim.health.ok(
      ('cell size measured: %dx%d px'):format(
        measured_size.width,
        measured_size.height
      )
    )
  else
    vim.health.warn(
      ('cell size not measurable, using %dx%d px; set terminal.cell_width_pixels/cell_height_pixels'):format(
        resolved_size.width,
        resolved_size.height
      )
    )
  end
end

local function report_pictures()
  local images = config_store.get().images --[[@as ImagesProps]]
  if not images.enabled then
    vim.health.info(PICTURES_OFF_MESSAGE)
    return
  end
  local protocol = terminal_capability.protocol()
  if protocol ~= GRAPHICS_PROTOCOL_ENUM.SIXEL then
    vim.health.info(PICTURES_NEED_SIXEL_FORMAT:format(protocol))
  end
  executable_health.report(
    images.command,
    CONVERTER_FOUND_FORMAT,
    CONVERTER_MISSING_FORMAT,
    CONVERTER_ADVICE
  )
  executable_health.report(
    images.ffmpeg,
    VIDEO_READER_FOUND_FORMAT,
    VIDEO_READER_MISSING_FORMAT,
    VIDEO_READER_ADVICE
  )
end

local function report_mods()
  for _, registered_mod in ipairs(mod_registry.list()) do
    local mod_props = registered_mod.props
    local mod_config = config_store.get_mod_config(mod_props.name)
    if mod_props.check_health and mod_config.enabled ~= false then
      mod_props.check_health(mod_config)
    end
  end
end

local function report_diagrams()
  local diagrams = config_store.get().diagrams or {}
  for _, language in ipairs(diagram_languages.names()) do
    local diagram = diagrams[language] or {}
    if diagram.enabled == false then
      vim.health.info(DIAGRAMS_OFF_FORMAT:format(language, language))
    elseif diagram.command then
      executable_health.report(
        diagram.command,
        DIAGRAM_RENDERER_FOUND_FORMAT:format(language),
        DIAGRAM_RENDERER_MISSING_FORMAT:format(language, language),
        DIAGRAM_RENDERER_ADVICE_BY_LANGUAGE[language]
      )
    end
  end
end

function health_report.run()
  vim.health.start 'scaled_markdown'
  report_neovim_version()
  report_parsers()
  report_renderers()
  report_terminal()
  report_pictures()
  report_diagrams()
  report_mods()
end

return health_report
