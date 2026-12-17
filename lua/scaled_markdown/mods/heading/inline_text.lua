local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local heading_highlight = require 'scaled_markdown.mods.heading.highlight'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local inline_plain_text = require 'scaled_markdown.core.text.inline_plain_text'
local link_mask = require 'scaled_markdown.core.text.link_mask'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local text_edits = require 'scaled_markdown.core.text.text_edits'

local LEADING_SPACE_PATTERN = '^%s+'
local TRAILING_SPACE_PATTERN = '%s+$'

---@class heading_inline_text
local inline_text = {}

---@param text string
---@param spans InlineSpanProps[]
---@param replace fun(span: InlineSpanProps, index: integer): string
---@return TextEditProps[]
local function collect_edits(text, spans, replace)
  ---@type TextEditProps[]
  local edits = {}
  for index, span in ipairs(spans) do
    edits[#edits + 1] = {
      start_index = span.start_index,
      end_index = span.end_index,
      replacement = replace(span, index),
    }
  end
  return vim.list_extend(edits, inline_plain_text.edits(text))
end

---@param ranges TextIndexRangeProps[]
---@param index integer
---@return boolean
local function is_inside(ranges, index)
  for _, range in ipairs(ranges) do
    if index >= range.start_index and index <= range.end_index then
      return true
    end
  end
  return false
end

---@param result HeadingPlainTextProps
---@param piece string
---@param is_link boolean
local function append(result, piece, is_link)
  local last_part = result.parts[#result.parts]
  local shown_piece = piece
  if not last_part or last_part:find(TRAILING_SPACE_PATTERN) then
    shown_piece = piece:gsub(LEADING_SPACE_PATTERN, '')
  end
  if shown_piece == '' then return end
  result.parts[#result.parts + 1] = shown_piece
  result.mask_parts[#result.mask_parts + 1] = link_mask.of(shown_piece, is_link)
end

---@param result HeadingPlainTextProps
local function trim_end(result)
  local last_index = #result.parts
  local last_part = result.parts[last_index]
  local space_start = last_part and last_part:find(TRAILING_SPACE_PATTERN)
  if not last_part or not space_start then return end
  local space_width = #last_part - space_start + 1
  result.parts[last_index] = last_part:sub(1, space_start - 1)
  result.mask_parts[last_index] =
    result.mask_parts[last_index]:sub(1, -space_width - 1)
end

---@param text string
---@param spans InlineSpanProps[]
---@param replace fun(span: InlineSpanProps, index: integer): string
---@return string text
---@return string link_mask
local function substitute(text, spans, replace)
  local link_ranges = inline_markup.link_text_ranges(text)
  ---@type HeadingPlainTextProps
  local result = { parts = {}, mask_parts = {} }
  text_edits.apply(
    text,
    collect_edits(text, spans, replace),
    function(piece, start_index)
      append(result, piece, is_inside(link_ranges, start_index))
    end
  )
  trim_end(result)
  return table.concat(result.parts), table.concat(result.mask_parts)
end

---@param text string
---@param spans InlineSpanProps[]
---@return string text
---@return string link_mask
function inline_text.to_plain(text, spans)
  return substitute(text, spans, function(span) return span.text end)
end

---@param spans InlineSpanProps[]
---@param options InlinePictureOptionsProps
---@return InlineSpanProps[] drawable_spans
---@return InlineSpanProps[] large_spans
local function split_by_size(spans, options)
  ---@type InlineSpanProps[]
  local drawable_spans = {}
  ---@type InlineSpanProps[]
  local large_spans = {}
  for _, span in ipairs(spans) do
    if span.request_picture then
      local fits = not span.can_draw_picture or span.can_draw_picture(options)
      table.insert(fits and drawable_spans or large_spans, span)
    end
  end
  return drawable_spans, large_spans
end

---@param text string
---@param spans InlineSpanProps[]
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
---@param layout? HeadingPictureLayoutProps
---@return InlineSpanProps[] inlaid_spans
---@return InlineSpanProps[] large_spans
function inline_text.add_pictures(text, spans, style_by_renderer, layout)
  local style = style_by_renderer[RENDERER_ENUM.GRAPHICS]
  if
    #spans == 0
    or not style
    or not graphics_renderer.is_available()
    or not magick_source.is_available()
  then
    return {}, {}
  end
  local options = vim.tbl_extend(
    'force',
    graphics_inlay.picture_options(graphics_renderer.font_size(style)),
    layout or {}
  )
  local inlaid_spans, large_spans = split_by_size(spans, options)
  local is_pending = false
  ---@type string[]
  local paths = {}
  ---@type boolean[]
  local keeps_colors = {}
  ---@type table<InlineSpanProps, integer>
  local picture_index_by_span = {}
  for index, span in ipairs(inlaid_spans) do
    local source = span.request_picture(options)
    if source == false then return {}, large_spans end
    is_pending = is_pending or source == nil
    paths[index] = source and source.path
    keeps_colors[index] = span.keeps_picture_colors == true
    picture_index_by_span[span] = index
  end
  if is_pending or #inlaid_spans == 0 then return inlaid_spans, large_spans end
  local inlay_text, inlay_link_mask = substitute(text, spans, function(span)
    local picture_index = picture_index_by_span[span]
    return picture_index and graphics_inlay.character(picture_index)
      or span.text
  end)
  style.inlay_paths = paths
  style.inlay_keeps_colors = keeps_colors
  style.inlay_text = inlay_text
  if style.link_color then style.inlay_link_mask = inlay_link_mask end
  return inlaid_spans, large_spans
end

---@param link_mask_text string
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
function inline_text.add_link_color(link_mask_text, style_by_renderer)
  local style = style_by_renderer[RENDERER_ENUM.GRAPHICS]
  local color = heading_highlight.link_color()
  if not style or not color or not link_mask.has_link(link_mask_text) then
    return
  end
  style.link_color = color
  style.link_mask = link_mask_text
end

return inline_text
