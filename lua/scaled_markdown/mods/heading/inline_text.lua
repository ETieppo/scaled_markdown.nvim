local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local heading_highlight = require 'scaled_markdown.mods.heading.highlight'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local link_mask = require 'scaled_markdown.core.text.link_mask'
local magick_source = require 'scaled_markdown.core.image.magick_source'

---@class heading_inline_text
local inline_text = {}

---@param first HeadingTextEditProps
---@param second HeadingTextEditProps
---@return boolean
local function by_position(first, second)
  if first.start_index ~= second.start_index then
    return first.start_index < second.start_index
  end
  return first.end_index > second.end_index
end

---@param text string
---@param spans InlineSpanProps[]
---@param replace fun(span: InlineSpanProps, index: integer): string
---@return HeadingTextEditProps[]
local function collect_edits(text, spans, replace)
  ---@type HeadingTextEditProps[]
  local edits = {}
  for index, span in ipairs(spans) do
    edits[#edits + 1] = {
      start_index = span.start_index,
      end_index = span.end_index,
      replacement = replace(span, index),
    }
  end
  for _, range in ipairs(inline_markup.syntax_ranges(text)) do
    edits[#edits + 1] = {
      start_index = range.start_index,
      end_index = range.end_index,
      replacement = '',
    }
  end
  table.sort(edits, by_position)
  return edits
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
  result.parts[#result.parts + 1] = piece
  result.mask_parts[#result.mask_parts + 1] = link_mask.of(piece, is_link)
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
  local next_index = 1
  for _, edit in ipairs(collect_edits(text, spans, replace)) do
    if edit.start_index >= next_index then
      append(
        result,
        text:sub(next_index, edit.start_index - 1),
        is_inside(link_ranges, next_index)
      )
      append(result, edit.replacement, is_inside(link_ranges, edit.start_index))
      next_index = edit.end_index + 1
    end
  end
  append(result, text:sub(next_index), is_inside(link_ranges, next_index))
  return table.concat(result.parts), table.concat(result.mask_parts)
end

---@param text string
---@param spans InlineSpanProps[]
---@return string text
---@return string link_mask
function inline_text.to_plain(text, spans)
  return substitute(text, spans, function(span) return span.text end)
end

---@param text string
---@param spans InlineSpanProps[]
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
function inline_text.add_pictures(text, spans, style_by_renderer)
  local style = style_by_renderer[RENDERER_ENUM.GRAPHICS]
  if
    #spans == 0
    or not style
    or not graphics_renderer.is_available()
    or not magick_source.is_available()
  then
    return
  end
  local options =
    graphics_inlay.picture_options(graphics_renderer.font_size(style))
  ---@type string[]
  local paths = {}
  for _, span in ipairs(spans) do
    local source = span.request_picture(options)
    if source then paths[#paths + 1] = source.path end
  end
  if #paths < #spans then return end
  local inlay_text, inlay_link_mask = substitute(
    text,
    spans,
    function(_, index) return graphics_inlay.character(index) end
  )
  style.inlay_paths = paths
  style.inlay_text = inlay_text
  if style.link_color then style.inlay_link_mask = inlay_link_mask end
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
