local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local GRADIENT_VARIANT_ENUM =
  require 'scaled_markdown.core.enums.gradient_variant_enum'
local color_math = require 'scaled_markdown.core.highlight.color_math'
local highlight_group_name =
  require 'scaled_markdown.core.highlight.highlight_group_name'
local config_store = require 'scaled_markdown.core.config.config_store'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local MINIMUM_STEPS = 2
local FILL_GROUP_SUFFIX = 'Fill'
local CUSTOM_PALETTE_STEP_SEPARATOR = '_'
local FILL_FOREGROUND_NAME_MARKER = 'on'
local BACKGROUND_NAME_MARKER = 'bg'
local FALLBACK_FILL_FOREGROUND = '#0b0b12'
local NORMAL_HIGHLIGHT = 'Normal'
---@type string[]
local THEME_START_GROUPS = { '@markup.heading.1.markdown', 'Title', 'Function' }
---@type string[]
local THEME_END_GROUPS =
  { '@markup.heading.2.markdown', 'Statement', 'Keyword' }
---@type string[]
local FALLBACK_COLORS = {
  '#6e4a0e',
  '#b8862b',
  '#f6dc8a',
  '#fff6d0',
  '#d4a13c',
}

---@class gradient_palette
local gradient_palette = {}

---@type string[]
local resolved_colors = FALLBACK_COLORS

---@alias GradientGroupNamesProps table<GradientVariantEnum, string[]>

---@type GradientGroupNamesProps
local group_names_by_variant = {
  [GRADIENT_VARIANT_ENUM.FOREGROUND] = {},
  [GRADIENT_VARIANT_ENUM.FILL] = {},
}
---@type table<string, GradientGroupNamesProps>
local custom_group_names_by_palette = {}

---@param ratio number
---@return number
local function clamp_ratio(ratio) return math.min(1, math.max(0, ratio)) end

---@param colors? string|string[]
---@return string[]?
local function normalize_colors(colors)
  if type(colors) == 'string' then return { colors } end
  if type(colors) == 'table' and #colors > 0 then return colors end
  return nil
end

---@return integer
local function resolve_step_count()
  return math.max(MINIMUM_STEPS, config_store.get().gradient.steps)
end

---@return string
local function resolve_fill_foreground()
  local configured_color = config_store.get().gradient.fill_foreground
  if configured_color then return configured_color end
  return theme_color_resolver.resolve_background(NORMAL_HIGHLIGHT)
    or FALLBACK_FILL_FOREGROUND
end

---@return string[]?
local function resolve_theme_colors()
  local theme_start_color =
    theme_color_resolver.resolve_foreground(THEME_START_GROUPS)
  local theme_end_color =
    theme_color_resolver.resolve_foreground(THEME_END_GROUPS)

  if not theme_start_color or not theme_end_color then return nil end
  if theme_start_color == theme_end_color then return nil end
  return { theme_start_color, theme_end_color }
end

---@return string[]
local function resolve_gradient_colors()
  return normalize_colors(config_store.get().gradient.colors)
    or resolve_theme_colors()
    or FALLBACK_COLORS
end

---@param variant? GradientVariantEnum
---@return string[]
local function resolve_group_names(variant)
  return group_names_by_variant[variant or GRADIENT_VARIANT_ENUM.FOREGROUND]
end

---@param colors? string|string[]
---@return string[]
function gradient_palette.colors(colors)
  return vim.deepcopy(colors and normalize_colors(colors) or resolved_colors)
end

---@param colors string[]
---@param ratio number
---@return string
local function interpolate_palette(colors, ratio)
  return color_math.interpolate_hex(colors, clamp_ratio(ratio))
end

---@param ratio number
---@return string
function gradient_palette.color_at(ratio)
  return interpolate_palette(resolved_colors, ratio)
end

---@param color? string
---@return integer?
local function to_cterm_index(color)
  return color and color_math.nearest_xterm_index(color_math.hex_to_rgb(color))
end

---@param palette_colors GradientPaletteColorsProps
---@param group_prefix string
---@return GradientGroupNamesProps
local function define_palette_groups(palette_colors, group_prefix)
  local step_count = resolve_step_count()
  ---@type GradientGroupNamesProps
  local palette_group_names = {
    [GRADIENT_VARIANT_ENUM.FOREGROUND] = {},
    [GRADIENT_VARIANT_ENUM.FILL] = {},
  }

  for step_index = 1, step_count do
    local ratio = (step_index - 1) / (step_count - 1)
    local foreground = interpolate_palette(palette_colors.fg, ratio)
    local background = palette_colors.bg
      and interpolate_palette(palette_colors.bg, ratio)
    local fill_text = background
        and palette_colors.has_explicit_fg
        and foreground
      or palette_colors.fill_foreground
    local fill_background = background or foreground
    local foreground_group = group_prefix .. step_index
    local fill_group = group_prefix .. FILL_GROUP_SUFFIX .. step_index

    vim.api.nvim_set_hl(0, foreground_group, {
      fg = foreground,
      bg = background,
      ctermfg = to_cterm_index(foreground),
      ctermbg = to_cterm_index(background),
      bold = true,
    })
    vim.api.nvim_set_hl(0, fill_group, {
      fg = fill_text,
      bg = fill_background,
      ctermfg = to_cterm_index(fill_text),
      ctermbg = to_cterm_index(fill_background),
      bold = true,
    })
    palette_group_names[GRADIENT_VARIANT_ENUM.FOREGROUND][step_index] =
      foreground_group
    palette_group_names[GRADIENT_VARIANT_ENUM.FILL][step_index] = fill_group
  end
  return palette_group_names
end

---@param palette GradientPaletteProps
---@return GradientPaletteColorsProps
local function resolve_palette_colors(palette)
  local explicit_fg = normalize_colors(palette.fg)
  return {
    fg = explicit_fg or resolved_colors,
    bg = normalize_colors(palette.bg),
    has_explicit_fg = explicit_fg ~= nil,
    fill_foreground = palette.fill_foreground or resolve_fill_foreground(),
  }
end

---@param palette GradientPaletteProps
---@param palette_colors GradientPaletteColorsProps
---@return string
local function build_custom_group_prefix(palette, palette_colors)
  ---@type string[]
  local name_parts = vim.deepcopy(palette_colors.fg)
  if palette_colors.bg then
    name_parts[#name_parts + 1] = BACKGROUND_NAME_MARKER
    vim.list_extend(name_parts, palette_colors.bg)
  end
  if palette.fill_foreground then
    vim.list_extend(
      name_parts,
      { FILL_FOREGROUND_NAME_MARKER, palette.fill_foreground }
    )
  end
  return highlight_group_name.for_colors(
    CORE_CONSTANTS.GRADIENT_HIGHLIGHT_PREFIX,
    name_parts
  ) .. CUSTOM_PALETTE_STEP_SEPARATOR
end

---@param palette GradientPaletteProps
---@return GradientGroupNamesProps
local function resolve_custom_group_names(palette)
  local palette_colors = resolve_palette_colors(palette)
  local group_prefix = build_custom_group_prefix(palette, palette_colors)
  local palette_group_names = custom_group_names_by_palette[group_prefix]
  if palette_group_names then return palette_group_names end
  palette_group_names = define_palette_groups(palette_colors, group_prefix)
  custom_group_names_by_palette[group_prefix] = palette_group_names
  return palette_group_names
end

---@param palette? GradientPaletteProps
---@return boolean
local function is_custom_palette(palette)
  return palette ~= nil
    and (
      normalize_colors(palette.fg) ~= nil
      or normalize_colors(palette.bg) ~= nil
      or palette.fill_foreground ~= nil
    )
end

---@param variant? GradientVariantEnum
---@param palette? GradientPaletteProps
---@return string[]
local function resolve_palette_group_names(variant, palette)
  if is_custom_palette(palette) then
    return resolve_custom_group_names(palette --[[@as GradientPaletteProps]])[variant or GRADIENT_VARIANT_ENUM.FOREGROUND]
  end
  if #resolve_group_names(variant) == 0 then
    gradient_palette.define_groups()
  end
  return resolve_group_names(variant)
end

function gradient_palette.define_groups()
  resolved_colors = resolve_gradient_colors()
  custom_group_names_by_palette = {}
  group_names_by_variant = define_palette_groups({
    fg = resolved_colors,
    has_explicit_fg = false,
    fill_foreground = resolve_fill_foreground(),
  }, CORE_CONSTANTS.GRADIENT_HIGHLIGHT_PREFIX)
end

---@param ratio number
---@param variant? GradientVariantEnum
---@param palette? GradientPaletteProps
---@return string
function gradient_palette.group_at(ratio, variant, palette)
  local group_names = resolve_palette_group_names(variant, palette)
  local step_index = math.floor(clamp_ratio(ratio) * (#group_names - 1) + 0.5)
    + 1
  return group_names[step_index]
end

---@param position integer
---@param total integer
---@param variant? GradientVariantEnum
---@param palette? GradientPaletteProps
---@return string
function gradient_palette.group_for_position(position, total, variant, palette)
  if total <= 1 then return gradient_palette.group_at(0, variant, palette) end
  return gradient_palette.group_at(position / (total - 1), variant, palette)
end

return gradient_palette
