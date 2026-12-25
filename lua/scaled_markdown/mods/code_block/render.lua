local GENERATED_BLOCK_OUTCOME_ENUM =
  require 'scaled_markdown.core.enums.generated_block_outcome_enum'
local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local border_line_builder =
  require 'scaled_markdown.core.border.border_line_builder'
local diagram_block = require 'scaled_markdown.mods.code_block.diagram_block'
local code_block_dto_builder =
  require 'scaled_markdown.mods.code_block.dto_builder'
local fenced_block_dto_builder =
  require 'scaled_markdown.mods.code_block.fenced_block_dto_builder'
local language_config =
  require 'scaled_markdown.mods.code_block.language_config'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local node_width = require 'scaled_markdown.core.render.node_width'
local pannable_block = require 'scaled_markdown.core.window.pannable_block'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local scrolled_line = require 'scaled_markdown.mods.code_block.scrolled_line'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local viewport_range = require 'scaled_markdown.core.render.viewport_range'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local BORDER_COLUMN_COUNT = 2
local TITLE_DECORATION_WIDTH = 6
local PAN_KEY_FORMAT = 'code_block:%d'

---@class CodeBlockScrollProps
---@field offset integer
---@field width integer
---@field tabstop integer
---@field first_row integer
---@field end_row integer

---@alias CodeBlockContextDto RenderContextDto<CodeBlockConfigProps>

---@class code_block_render
local code_block_render = {}

---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
---@return integer
local function measure_content_width(code_block_dto, context_dto)
  local widest = 0
  for row = code_block_dto.first_content_row, code_block_dto.last_content_row do
    widest = math.max(
      widest,
      node_width.measure_source_width(
        context_dto.line_at(row),
        code_block_dto.left_col
      )
    )
  end
  return widest
end

---@param language string?
---@param language_props CodeBlockLanguageProps
---@return string?
local function build_title(language, language_props)
  if not language or language == '' then return nil end
  return (language_props.icon or '') .. language
end

---@param content_width integer
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
---@return integer
local function resolve_box_width(content_width, code_block_dto, context_dto)
  local mod_config = context_dto.mod_config
  local padded_width = content_width
    + BORDER_COLUMN_COUNT
    + (mod_config.horizontal_padding or 0) * 2
  local title_width = utf8_text.display_width(
    build_title(code_block_dto.language, mod_config) or ''
  ) + TITLE_DECORATION_WIDTH
  local available_width = node_width.resolve(
    context_dto.text_area_width,
    mod_config
  ) - code_block_dto.left_col

  return math.min(
    math.max(padded_width, mod_config.min_width or 0, title_width),
    available_width
  )
end

---@param row integer
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
---@return string
local function read_content(row, code_block_dto, context_dto)
  return context_dto.line_at(row):sub(code_block_dto.left_col + 1)
end

---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
---@param tabstop integer
---@return integer
local function measure_scrolled_width(code_block_dto, context_dto, tabstop)
  local widest = 0
  for row = code_block_dto.first_content_row, code_block_dto.last_content_row do
    widest = math.max(
      widest,
      scrolled_line.measure(
        read_content(row, code_block_dto, context_dto),
        tabstop
      )
    )
  end
  return widest
end

---@param box_width integer
---@param content_width integer
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
---@return CodeBlockScrollProps?
local function resolve_scroll(
  box_width,
  content_width,
  code_block_dto,
  context_dto
)
  local shown_width = box_width
    - BORDER_COLUMN_COUNT
    - (context_dto.mod_config.horizontal_padding or 0) * 2
  if content_width <= shown_width then return nil end
  local tabstop = vim.bo[context_dto.buf].tabstop
  local widest = measure_scrolled_width(code_block_dto, context_dto, tabstop)
  if widest <= shown_width then return nil end
  local key = PAN_KEY_FORMAT:format(code_block_dto.first_content_row)
  pannable_block.register(context_dto.buf, {
    key = key,
    first_row = code_block_dto.first_content_row,
    last_row = code_block_dto.last_content_row,
    keys = context_dto.mod_config.keys,
  })
  local first_row, end_row =
    viewport_range.resolve(context_dto.win, context_dto.buf)
  return {
    offset = picture_pan.resolve(context_dto.buf, key, widest - shown_width),
    width = shown_width,
    tabstop = tabstop,
    first_row = first_row,
    end_row = end_row,
  }
end

---@param row integer
---@param scroll CodeBlockScrollProps
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function clip_row(row, scroll, code_block_dto, context_dto)
  if row < scroll.first_row or row >= scroll.end_row then return end
  local left_col = code_block_dto.left_col
  local clip = scrolled_line.clip(
    read_content(row, code_block_dto, context_dto),
    scroll.offset,
    scroll.width,
    scroll.tabstop
  )
  for _, padding in ipairs(clip.paddings) do
    context_dto.writer.set_extmark(row, left_col + padding.col, {
      virt_text = { virtual_text_chunks.padding(padding.width) },
      virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.INLINE,
    })
  end
  for _, range in ipairs(clip.hidden_ranges) do
    concealed_range.hide(
      context_dto.writer,
      row,
      left_col + range.start_col,
      row,
      left_col + range.end_col
    )
  end
end

---@param row integer
---@param border_text string
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function overlay_border(row, border_text, code_block_dto, context_dto)
  local source_width = node_width.measure_source_width(
    context_dto.line_at(row),
    code_block_dto.left_col
  )
  local border_width = utf8_text.display_width(border_text)

  context_dto.writer.set_extmark(row, code_block_dto.left_col, {
    virt_text = gradient_chunks.from_segments({
      { text = border_text },
      {
        text = string.rep(' ', math.max(0, source_width - border_width)),
        highlight = CORE_CONSTANTS.PADDING_HIGHLIGHT,
      },
    }, border_width, context_dto.mod_config),
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
  })
end

---@param row integer
---@param highlight_group string
---@param box_width integer
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function render_side_borders(
  row,
  highlight_group,
  box_width,
  code_block_dto,
  context_dto
)
  local line = context_dto.line_at(row)
  local vertical = border_line_builder.vertical()

  context_dto.writer.set_extmark(
    row,
    math.min(code_block_dto.left_col, #line),
    {
      virt_text = {
        virtual_text_chunks.padding(utf8_text.display_width(vertical)),
        virtual_text_chunks.padding(
          context_dto.mod_config.horizontal_padding or 0
        ),
      },
      virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.INLINE,
    }
  )

  for _, border_col in ipairs {
    code_block_dto.left_col,
    code_block_dto.left_col + box_width - 1,
  } do
    context_dto.writer.set_extmark(row, 0, {
      virt_text = { { vertical, highlight_group } },
      virt_text_win_col = border_col,
    })
  end
end

---@param row integer
---@param prefix_row integer
---@param border_text string
---@param is_above boolean
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function attach_virtual_border(
  row,
  prefix_row,
  border_text,
  is_above,
  code_block_dto,
  context_dto
)
  local chunks = vim.list_extend(
    context_dto.decorate_line_prefix(prefix_row, code_block_dto.left_col),
    gradient_chunks.from_text(border_text, nil, context_dto.mod_config)
  )

  context_dto.writer.set_extmark(row, 0, {
    virt_lines = { chunks },
    virt_lines_above = is_above,
  })
end

---@param code_block_dto CodeBlockDto
---@return boolean
local function has_content_rows(code_block_dto)
  return code_block_dto.first_content_row <= code_block_dto.last_content_row
end

---@param fence_row integer?
---@param border_text string
---@param anchor_row integer
---@param is_above boolean
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function render_border(
  fence_row,
  border_text,
  anchor_row,
  is_above,
  code_block_dto,
  context_dto
)
  if fence_row and not has_content_rows(code_block_dto) then
    overlay_border(fence_row, border_text, code_block_dto, context_dto)
    return
  end
  if fence_row then
    if context_dto.writer.is_revealed(fence_row) then return end
    concealed_range.hide_line(context_dto.writer, fence_row)
  end
  attach_virtual_border(
    anchor_row,
    fence_row or anchor_row,
    border_text,
    is_above,
    code_block_dto,
    context_dto
  )
end

---@param box_width integer
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function render_top_border(box_width, code_block_dto, context_dto)
  render_border(
    code_block_dto.opening_fence_row,
    border_line_builder.build_top(
      box_width,
      build_title(code_block_dto.language, context_dto.mod_config)
    ),
    code_block_dto.first_content_row,
    true,
    code_block_dto,
    context_dto
  )
end

---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
---@return integer?
local function find_blank_row_after_closing_fence(code_block_dto, context_dto)
  local fence_row = code_block_dto.closing_fence_row
  if not fence_row or not has_content_rows(code_block_dto) then return nil end
  local following_row = fence_row + 1
  if following_row >= vim.api.nvim_buf_line_count(context_dto.buf) then
    return nil
  end
  if context_dto.writer.is_revealed(following_row) then return nil end
  if not utf8_text.is_blank(context_dto.line_at(following_row)) then
    return nil
  end
  return following_row
end

---@param box_width integer
---@param code_block_dto CodeBlockDto
---@param context_dto CodeBlockContextDto
local function render_bottom_border(box_width, code_block_dto, context_dto)
  local blank_row =
    find_blank_row_after_closing_fence(code_block_dto, context_dto)
  render_border(
    code_block_dto.closing_fence_row,
    border_line_builder.build_bottom(box_width),
    blank_row or code_block_dto.last_content_row,
    blank_row ~= nil,
    code_block_dto,
    context_dto
  )
end

---@param capture_dto CaptureDto
---@param mod_context_dto RenderContextDto<ModConfigProps>
function code_block_render.render(capture_dto, mod_context_dto)
  local code_block_dto =
    code_block_dto_builder.build(capture_dto, mod_context_dto.buf)
  local language_props = language_config.resolve(
    mod_context_dto.mod_config --[[@as CodeBlockConfigProps]],
    code_block_dto.language
  )
  if not config_toggle.is_enabled(language_props) then return end
  ---@type CodeBlockContextDto
  local context_dto =
    render_context_builder.with_mod_config(mod_context_dto, language_props)
  local fenced_block_dto =
    fenced_block_dto_builder.build(code_block_dto, context_dto.line_at)
  if
    fenced_block_dto
    and (
      diagram_block.render(context_dto, fenced_block_dto)
        == GENERATED_BLOCK_OUTCOME_ENUM.DRAWN
      or context_dto.render_fenced_block(fenced_block_dto)
    )
  then
    return
  end
  local content_width = measure_content_width(code_block_dto, context_dto)
  local box_width =
    resolve_box_width(content_width, code_block_dto, context_dto)
  local first_row = code_block_dto.opening_fence_row
    or code_block_dto.first_content_row
  local last_row = code_block_dto.closing_fence_row
    or code_block_dto.last_content_row

  local scroll =
    resolve_scroll(box_width, content_width, code_block_dto, context_dto)

  render_top_border(box_width, code_block_dto, context_dto)

  for row = code_block_dto.first_content_row, code_block_dto.last_content_row do
    local highlight_group = gradient_palette.group_for_position(
      row - first_row,
      last_row - first_row + 1,
      nil,
      context_dto.mod_config
    )
    render_side_borders(
      row,
      highlight_group,
      box_width,
      code_block_dto,
      context_dto
    )
    if scroll then clip_row(row, scroll, code_block_dto, context_dto) end
  end

  render_bottom_border(box_width, code_block_dto, context_dto)
end

return code_block_render
