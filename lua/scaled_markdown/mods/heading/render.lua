local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local config_store = require 'scaled_markdown.core.config.config_store'
local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local art_store = require 'scaled_markdown.mods.heading.art_store'
local dto_builder = require 'scaled_markdown.mods.heading.dto_builder'
local inline_text = require 'scaled_markdown.mods.heading.inline_text'
local heading_alignment =
  require 'scaled_markdown.mods.heading.heading_alignment'
local heading_pictures = require 'scaled_markdown.mods.heading.heading_pictures'
local heading_pictures_below =
  require 'scaled_markdown.mods.heading.heading_pictures_below'
local icon_column = require 'scaled_markdown.mods.heading.icon_column'
local renderer_style = require 'scaled_markdown.mods.heading.renderer_style'
local level_config = require 'scaled_markdown.mods.heading.level_config'
local line_builder = require 'scaled_markdown.mods.heading.line_builder'
local node_width = require 'scaled_markdown.core.render.node_width'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'
local style_resolver = require 'scaled_markdown.mods.heading.style_resolver'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'
local wrapped_line = require 'scaled_markdown.core.render.wrapped_line'

local SINGLE_LINE_ROWS = 1

---@alias HeadingContextDto RenderContextDto<HeadingConfigProps>

---@class heading_render
local heading_render = {}

---@param heading_dto HeadingDto
---@param context_dto HeadingContextDto
local function hide_setext_underline(heading_dto, context_dto)
  if heading_dto.underline_row then
    concealed_range.hide_line(context_dto.writer, heading_dto.underline_row)
  end
end

---@param heading_dto HeadingDto
---@param context_dto HeadingContextDto
---@return boolean
local function hide_wrapped_source(heading_dto, context_dto)
  local row = heading_dto.row
  local line = context_dto.line_at(row)
  local text_width = shared_text_area.resolve(context_dto).width
  if
    not concealed_columns.is_concealing(context_dto.win)
    or not wrapped_line.does_wrap(context_dto.win, line, text_width)
  then
    return false
  end
  concealed_range.hide(
    context_dto.writer,
    row,
    heading_dto.start_col,
    row,
    #line
  )
  return true
end

---@param art_line string
---@param art_width integer
---@param text_art_dto TextArtProps
---@param art_props HeadProps
---@return [string, string][]
local function color_art_line(art_line, art_width, text_art_dto, art_props)
  if text_art_dto.highlight then
    return { { art_line, text_art_dto.highlight } }
  end
  return gradient_chunks.from_text(art_line, art_width, art_props)
end

---@param icon_chunks [string, string][]
---@param art_chunks [string, string][]
---@param start_col integer
---@return [string, string][]
local function build_art_line_chunks(icon_chunks, art_chunks, start_col)
  ---@type [string, string][]
  local chunks = {}
  if start_col > 0 then chunks[1] = virtual_text_chunks.padding(start_col) end
  vim.list_extend(chunks, icon_chunks)
  return vim.list_extend(chunks, art_chunks)
end

---@param chunks [string, string][]
---@param covered_width integer
---@param target_width integer
---@return [string, string][]
local function append_padding(chunks, covered_width, target_width)
  if target_width > covered_width then
    chunks[#chunks + 1] =
      virtual_text_chunks.padding(target_width - covered_width)
  end
  return chunks
end

---@param heading_dto HeadingDto
---@param text_art_dto TextArtProps
---@param head_props HeadProps
---@param context_dto HeadingContextDto
local function render_text_art(
  heading_dto,
  text_art_dto,
  head_props,
  context_dto
)
  local art_lines = text_art_dto.lines
  local art_width = utf8_text.max_display_width(art_lines)
  local art_props = renderer_style.of(head_props, text_art_dto.renderer)
  local icon_row = icon_column.row(art_props, #art_lines)
  local icon_column_width = icon_column.measure(art_props)
  local offset = heading_alignment.center_offset(
    heading_dto,
    art_props,
    context_dto,
    icon_column_width + art_width
  )
  local first_line_chunks = append_padding(
    build_art_line_chunks(
      icon_column.build(art_props, icon_row == 1),
      color_art_line(art_lines[1], art_width, text_art_dto, art_props),
      offset
    ),
    offset + icon_column_width + utf8_text.display_width(art_lines[1]),
    node_width.measure_source_width(
      context_dto.line_at(heading_dto.row),
      heading_dto.start_col
    )
  )
  ---@type [string, string][][]
  local extra_lines = {}
  for line_index = 2, #art_lines do
    extra_lines[#extra_lines + 1] = build_art_line_chunks(
      icon_column.build(art_props, icon_row == line_index),
      color_art_line(art_lines[line_index], art_width, text_art_dto, art_props),
      heading_dto.start_col + offset
    )
  end
  local is_source_hidden = hide_wrapped_source(heading_dto, context_dto)
  context_dto.writer.set_extmark(heading_dto.row, heading_dto.start_col, {
    virt_text = first_line_chunks,
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
    virt_lines = extra_lines,
  })
  hide_setext_underline(heading_dto, context_dto)
  if
    text_art_dto.positioned_image_id
    and not context_dto.writer.is_revealed(heading_dto.row)
  then
    image_placement_registry.add(context_dto.buf, {
      row = heading_dto.row,
      col = heading_dto.start_col + icon_column_width,
      col_offset = offset > 0
          and heading_dto.start_col + offset + icon_column_width
        or nil,
      image_id = text_art_dto.positioned_image_id,
      hides_source = is_source_hidden or nil,
    })
  end
end

---@param heading_dto HeadingDto
---@param head_props HeadProps
---@param has_pictures_below boolean
---@param context_dto HeadingContextDto
local function render_single_line_text(
  heading_dto,
  head_props,
  has_pictures_below,
  context_dto
)
  local plain_props = renderer_style.plain(head_props)
  local is_empty = heading_dto.text == '' and not has_pictures_below
  if is_empty or not config_toggle.is_enabled(plain_props) then return end
  local line_chunks = line_builder.build(heading_dto, plain_props)
  local offset = heading_alignment.center_offset(
    heading_dto,
    plain_props,
    context_dto,
    virtual_text_chunks.measure_width(line_chunks)
  )
  if offset > 0 then
    table.insert(line_chunks, 1, virtual_text_chunks.padding(offset))
  end
  local text_chunks = append_padding(
    line_chunks,
    virtual_text_chunks.measure_width(line_chunks),
    node_width.measure_source_width(
      context_dto.line_at(heading_dto.row),
      heading_dto.start_col
    )
  )
  hide_wrapped_source(heading_dto, context_dto)
  context_dto.writer.set_extmark(heading_dto.row, heading_dto.start_col, {
    virt_text = text_chunks,
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
  })
  hide_setext_underline(heading_dto, context_dto)
end

---@param heading_dto HeadingDto
---@param context_dto HeadingContextDto
---@return TextArtProps?
local function recall_revealed_art(heading_dto, context_dto)
  if not context_dto.writer.is_revealed(heading_dto.row) then return nil end
  if not text_art_service.is_active() then return nil end
  return art_store.recall(context_dto.buf, heading_dto.row)
end

---@param heading_dto HeadingDto
---@param head_props HeadProps
---@param available_width integer
---@param context_dto HeadingContextDto
---@return table<RendererEnum, TextArtStyleProps> style_by_renderer
---@return HeadingPictureProps[] pictures_below
local function prepare_styles(
  heading_dto,
  head_props,
  available_width,
  context_dto
)
  local style_by_renderer = style_resolver.resolve(head_props)
  local source_text = heading_dto.text
  local spans = context_dto.inline_spans(source_text)
  local plain_text, link_mask = inline_text.to_plain(source_text, spans)
  heading_dto.text = plain_text
  if head_props.link_color then
    heading_dto.link_mask = link_mask
    inline_text.add_link_color(link_mask, style_by_renderer)
  end
  local pictures_below = heading_pictures.add(
    heading_dto,
    source_text,
    spans,
    style_by_renderer,
    available_width,
    context_dto
  )
  return style_by_renderer, pictures_below
end

---@param heading_dto HeadingDto
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
---@param available_width integer
---@return TextArtProps?
local function request_art(heading_dto, style_by_renderer, available_width)
  local graphics_style = style_by_renderer[RENDERER_ENUM.GRAPHICS]
  local has_pictures = graphics_style and graphics_style.inlay_paths
  if heading_dto.text == '' and not has_pictures then return nil end
  return text_art_service.request(
    heading_dto.text,
    style_by_renderer,
    available_width
  )
end

---@param capture_dto CaptureDto
---@param mod_context_dto RenderContextDto<ModConfigProps>
function heading_render.render(capture_dto, mod_context_dto)
  ---@type HeadingContextDto
  local context_dto = mod_context_dto
  local heading_dto = dto_builder.build(capture_dto, context_dto.buf)
  if not heading_dto or heading_dto.text == '' then return end
  local head_props =
    level_config.resolve(context_dto.mod_config, heading_dto.level)
  local style_props = renderer_style.of(head_props, config_store.get().renderer)
  local available_width = math.max(
    1,
    node_width.resolve(context_dto.text_area_width, style_props)
      - heading_dto.start_col
      - icon_column.measure(style_props)
  )
  local style_by_renderer, pictures_below =
    prepare_styles(heading_dto, head_props, available_width, context_dto)
  local text_art_dto = recall_revealed_art(heading_dto, context_dto)
    or request_art(heading_dto, style_by_renderer, available_width)
  if text_art_dto then
    art_store.remember(context_dto.buf, heading_dto.row, text_art_dto)
    render_text_art(heading_dto, text_art_dto, head_props, context_dto)
  else
    art_store.forget(context_dto.buf, heading_dto.row)
    render_single_line_text(
      heading_dto,
      head_props,
      #pictures_below > 0,
      context_dto
    )
  end
  heading_pictures_below.render(
    heading_dto,
    pictures_below,
    text_art_dto and #text_art_dto.lines or SINGLE_LINE_ROWS,
    style_props,
    context_dto
  )
end

return heading_render
