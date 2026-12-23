local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local buffer_renderer_registry =
  require 'scaled_markdown.core.render.buffer_renderer_registry'
local config_store = require 'scaled_markdown.core.config.config_store'
local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local extmark_batch = require 'scaled_markdown.core.render.extmark_batch'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local html_alignment = require 'scaled_markdown.core.html.html_alignment'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local fenced_block_renderer =
  require 'scaled_markdown.core.render.fenced_block_renderer'
local inline_span_reader =
  require 'scaled_markdown.core.render.inline_span_reader'
local inline_style_reader =
  require 'scaled_markdown.core.render.inline_style_reader'
local line_prefix_decorator =
  require 'scaled_markdown.core.render.line_prefix_decorator'
local mod_registry = require 'scaled_markdown.core.registry.mod_registry'
local picture_lifecycle = require 'scaled_markdown.core.image.picture_lifecycle'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local reveal_range = require 'scaled_markdown.core.render.reveal_range'
local treesitter_capture_iterator =
  require 'scaled_markdown.core.parser.treesitter_capture_iterator'
local viewport_range = require 'scaled_markdown.core.render.viewport_range'
local window_geometry = require 'scaled_markdown.core.render.window_geometry'
local plugin_notifier =
  require 'scaled_markdown.core.notification.plugin_notifier'

---@class render_pipeline
local render_pipeline = {}

local namespace_id =
  vim.api.nvim_create_namespace(CORE_CONSTANTS.NAMESPACE_NAME)
---@type table<string, boolean>
local reported_mod_failures = {}

---@param mod_name string
---@param error_message string
local function report_mod_failure(mod_name, error_message)
  if reported_mod_failures[mod_name] then return end
  reported_mod_failures[mod_name] = true
  plugin_notifier.notify(
    ("mod '%s' failed: %s"):format(mod_name, error_message),
    vim.log.levels.ERROR
  )
end

---@param registered_mod RegisteredModProps
---@param trees_by_language table<string, TSTree[]>
---@param base_context_dto RenderContextDto<ModConfigProps>
---@param start_row integer
---@param end_row integer
local function render_mod(
  registered_mod,
  trees_by_language,
  base_context_dto,
  start_row,
  end_row
)
  local mod_name = registered_mod.props.name
  local mod_config = config_store.get_mod_config(mod_name)
  if not config_toggle.is_enabled(mod_config) then return end
  local context_dto =
    render_context_builder.with_mod_config(base_context_dto, mod_config)
  ---@type boolean, any
  local ok, error_message = pcall(
    treesitter_capture_iterator.for_each_capture,
    trees_by_language,
    registered_mod,
    base_context_dto.buf,
    start_row,
    end_row,
    ---@param capture_dto CaptureDto
    function(capture_dto) registered_mod.props.render(capture_dto, context_dto) end
  )
  if not ok then report_mod_failure(mod_name, tostring(error_message)) end
end

---@param registered_mod RegisteredModProps
---@param base_context_dto RenderContextDto<ModConfigProps>
---@param entries ExtmarkBatchEntryProps[]
---@param start_row integer
---@param end_row integer
local function finish_mod_render(
  registered_mod,
  base_context_dto,
  entries,
  start_row,
  end_row
)
  local finish_render = registered_mod.props.finish_render
  if not finish_render then return end
  local mod_name = registered_mod.props.name
  local mod_config = config_store.get_mod_config(mod_name)
  if not config_toggle.is_enabled(mod_config) then return end
  ---@type boolean, any
  local ok, error_message = pcall(
    finish_render,
    render_context_builder.with_mod_config(base_context_dto, mod_config),
    entries,
    start_row,
    end_row
  )
  if not ok then report_mod_failure(mod_name, tostring(error_message)) end
end

---@return integer
function render_pipeline.namespace_id() return namespace_id end

---@param buf integer
function render_pipeline.clear(buf)
  for _, registered_mod in ipairs(mod_registry.list()) do
    if registered_mod.props.release then registered_mod.props.release(buf) end
  end
  image_placement_registry.clear(buf)
  inlaid_picture_registry.clear(buf)
  picture_lifecycle.clear(buf)
  html_alignment.release(buf)
  extmark_batch.forget(buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, namespace_id, 0, -1)
  end
  positioned_image_painter.schedule()
end

---@param buf integer
function render_pipeline.render(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local own_renderer = buffer_renderer_registry.get(buf)
  if own_renderer then
    own_renderer()
    return
  end
  local current_win = vim.api.nvim_get_current_win()
  local win = vim.api.nvim_win_get_buf(current_win) == buf and current_win
    or vim.fn.bufwinid(buf)
  if win == -1 then return end
  local start_row, end_row = viewport_range.resolve(win, buf)
  local trees_by_language =
    treesitter_capture_iterator.collect_trees_by_language(
      buf,
      start_row,
      end_row
    )
  if not trees_by_language then
    render_pipeline.clear(buf)
    return
  end
  image_placement_registry.clear(buf)
  inlaid_picture_registry.clear(buf)
  picture_lifecycle.begin_render(buf)
  local revealed_rows =
    reveal_range.collect_revealed_rows(win, config_store.get().reveal)
  local batch = extmark_batch.new(buf, namespace_id)
  local writer = extmark_writer.new(
    buf,
    namespace_id,
    revealed_rows,
    window_geometry.text_offset(win),
    batch,
    reveal_range.collect_edited_rows(win)
  )
  local base_context_dto = render_context_builder.build(buf, win, writer)
  ---@param mod_config ModConfigProps
  ---@return RenderContextDto<ModConfigProps>
  local function build_mod_context(mod_config)
    return render_context_builder.with_mod_config(base_context_dto, mod_config)
  end
  base_context_dto.decorate_line_prefix = line_prefix_decorator.new(
    mod_registry.list(),
    base_context_dto.line_at,
    build_mod_context
  )
  base_context_dto.inline_spans =
    inline_span_reader.new(mod_registry.list(), build_mod_context)
  base_context_dto.inline_styles =
    inline_style_reader.new(mod_registry.list(), build_mod_context)
  base_context_dto.render_fenced_block =
    fenced_block_renderer.new(mod_registry.list(), build_mod_context)
  for _, registered_mod in ipairs(mod_registry.list()) do
    render_mod(
      registered_mod,
      trees_by_language,
      base_context_dto,
      start_row,
      end_row
    )
  end
  for _, registered_mod in ipairs(mod_registry.list()) do
    finish_mod_render(
      registered_mod,
      base_context_dto,
      batch.list(),
      start_row,
      end_row
    )
  end
  picture_lifecycle.commit(buf, batch)
  positioned_image_painter.schedule()
end

return render_pipeline
