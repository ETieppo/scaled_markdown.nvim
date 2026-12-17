local animation_player = require 'scaled_markdown.core.image.animation_player'
local art_cache = require 'scaled_markdown.core.render.art_cache'
local autocmd_registry = require 'scaled_markdown.core.autocmd.autocmd_registry'
local buffer_attachment =
  require 'scaled_markdown.core.buffer.buffer_attachment'
local config_store = require 'scaled_markdown.core.config.config_store'
local frame_pacer = require 'scaled_markdown.core.terminal.frame_pacer'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local highlight_setup = require 'scaled_markdown.core.setup.highlight_setup'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local image_redraw_watcher =
  require 'scaled_markdown.core.render.image_redraw_watcher'
local inlaid_picture_predicate =
  require 'scaled_markdown.core.render.inlaid_picture_predicate'
local mod_registry = require 'scaled_markdown.core.registry.mod_registry'
local neovim_version = require 'scaled_markdown.core.setup.neovim_version'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local synchronized_frame =
  require 'scaled_markdown.core.terminal.synchronized_frame'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'
local user_command = require 'scaled_markdown.core.command.user_command'

local UNSUPPORTED_NEOVIM_MESSAGE =
  'scaled_markdown.nvim requires neovim %s or newer'

---@class plugin_setup
local plugin_setup = {}

local function rerender_all_art()
  positioned_image_painter.reset()
  art_cache.clear()
  buffer_attachment.schedule_refresh_all()
end

local function refresh_on_terminal_change()
  positioned_image_painter.request_repaint()
  if not tmux_client.is_inside() then return end
  local previous_protocol = terminal_capability.protocol()
  tmux_client.reset()
  if terminal_capability.protocol() ~= previous_protocol then
    rerender_all_art()
  end
end

local function release_resources()
  process_runner.stop_all()
  synchronized_frame.wait_until_shown()
  art_cache.clear()
  image_file_watcher.reset()
  tmux_client.restore_passthrough()
end

---@param user_config? ConfigProps
---@param mod_props_list ModProps[]
function plugin_setup.run(user_config, mod_props_list)
  if not neovim_version.is_supported() then
    vim.notify(
      UNSUPPORTED_NEOVIM_MESSAGE:format(neovim_version.MINIMUM_VERSION_TEXT),
      vim.log.levels.ERROR
    )
    return
  end
  tmux_client.reset()
  positioned_image_painter.reset()
  mod_registry.register_all(mod_props_list)
  config_store.setup(
    user_config,
    mod_registry.collect_default_configs(),
    mod_registry.collect_config_schemas()
  )
  art_cache.clear()
  text_art_service.set_ready_listener(buffer_attachment.schedule_refresh_all)
  image_service.set_ready_listener(buffer_attachment.schedule_refresh_all)
  generated_picture.set_ready_listener(buffer_attachment.schedule_refresh_all)
  inline_picture_wrap.set_changed_listener(
    buffer_attachment.schedule_refresh_all
  )
  picture_pan.set_changed_listener(buffer_attachment.schedule_refresh_all)
  picture_zoom.set_changed_listener(buffer_attachment.schedule_refresh_all)
  image_file_watcher.reset()
  image_file_watcher.set_listener(buffer_attachment.schedule_refresh_all)
  positioned_image_painter.set_painted_listener(animation_player.on_painted)
  highlight_setup.apply()
  image_redraw_watcher.start()
  user_command.register()
  inlaid_picture_predicate.register()
  autocmd_registry.register {
    on_colorscheme_changed = function()
      art_cache.clear()
      highlight_setup.apply()
    end,
    on_exit = release_resources,
    on_terminal_changed = refresh_on_terminal_change,
    on_layout_changed = positioned_image_painter.request_repaint,
  }
  frame_pacer.start()
  terminal_query.start(rerender_all_art)
  autocmd_registry.attach_existing_buffers()
end

return plugin_setup
