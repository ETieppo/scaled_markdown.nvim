local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local art_cache = require 'scaled_markdown.core.render.art_cache'
local buffer_attachment =
  require 'scaled_markdown.core.buffer.buffer_attachment'
local config_store = require 'scaled_markdown.core.config.config_store'
local renderer_switch = require 'scaled_markdown.core.command.renderer_switch'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'

---@type table<string, SubcommandHandlerProps>
local subcommand_handlers = {}

subcommand_handlers.enable = {
  run = function() buffer_attachment.attach(0) end,
}

subcommand_handlers.disable = {
  run = function() buffer_attachment.detach(0) end,
}

subcommand_handlers.toggle = {
  run = function() buffer_attachment.toggle(0) end,
}

subcommand_handlers.refresh = {
  run = function()
    tmux_client.reset()
    art_cache.clear()
    buffer_attachment.refresh_all()
  end,
}

subcommand_handlers.renderer = {
  run = function(arguments)
    local renderer = arguments[1]
    if not config_store.is_valid_renderer(renderer) then
      error(('unknown renderer: %s'):format(tostring(renderer)))
    end

    renderer_switch.apply(renderer)
  end,

  complete = function() return vim.tbl_values(RENDERER_ENUM) end,
}

return subcommand_handlers
