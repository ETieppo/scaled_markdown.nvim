local LATEX_RENDERER_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_renderer_enum'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local generated_block = require 'scaled_markdown.core.image.generated_block'
local latex_formula_line =
  require 'scaled_markdown.mods.latex.latex_formula_line'
local latex_picture_colors =
  require 'scaled_markdown.mods.latex.latex_picture_colors'
local latex_symbol_colorizer =
  require 'scaled_markdown.mods.latex.latex_symbol_colorizer'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local ratex_generator = require 'scaled_markdown.mods.latex.ratex_generator'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local FONT_SIZE_PER_CELL_HEIGHT = 0.8
local MIN_FONT_SIZE = 8
local DISPLAY_STYLE = 'display'
local INLINE_STYLE = 'inline'
local UNCOLORED_KEY = ''

---@class latex_picture
---@field FONT_SIZE_PER_CELL_HEIGHT number
local latex_picture = { FONT_SIZE_PER_CELL_HEIGHT = FONT_SIZE_PER_CELL_HEIGHT }

---@type table<string, PictureGeneratorProps>
local generator_by_command = {}

---@param mod_config LatexConfigProps
---@return boolean
function latex_picture.is_wanted(mod_config)
  return mod_config.renderer ~= LATEX_RENDERER_ENUM.TEXT
    and executable_lookup.exists_cached(mod_config.command)
end

---@param command string
---@return PictureGeneratorProps
function latex_picture.generator_for(command)
  local generator = generator_by_command[command]
  if not generator then
    generator = ratex_generator.new(command)
    generator_by_command[command] = generator
  end
  return generator
end

---@return integer
function latex_picture.font_size()
  return math.max(
    MIN_FONT_SIZE,
    number_rounding.round(
      terminal_cell_size.resolve().height * FONT_SIZE_PER_CELL_HEIGHT
    )
  )
end

---@param latex_block_dto LatexBlockDto
---@param context_dto RenderContextDto<LatexConfigProps>
---@return GeneratedBlockOutcomeEnum?
function latex_picture.render(latex_block_dto, context_dto)
  local mod_config = context_dto.mod_config
  if not latex_picture.is_wanted(mod_config) then return nil end
  local formula = latex_formula_line.build(latex_block_dto.source)
  if formula == '' then return nil end
  local font_size = latex_picture.font_size()
  local colors = latex_picture_colors.resolve(mod_config)
  local colored_text =
    latex_symbol_colorizer.colorize(formula, colors, latex_block_dto.is_display)
  local row_slices = latex_block_dto.row_slices
  ---@type RatexJobOptionsProps
  local options = {
    font_size = font_size,
    color = colors.base,
    is_inline = not latex_block_dto.is_display,
    colored_text = colored_text,
  }
  ---@param size number
  ---@return string[]
  local function build_key_parts(size)
    return {
      tostring(size),
      colors.base,
      latex_block_dto.is_display and DISPLAY_STYLE or INLINE_STYLE,
      colored_text or UNCOLORED_KEY,
    }
  end
  local first_row = row_slices[1].row
  local last_row = row_slices[#row_slices].row
  local has_fences = latex_block_dto.block_last_row ~= nil
  local keeps_marker = latex_block_dto.marker_prefix ~= nil
    and last_row > first_row
  return generated_block.render(context_dto, {
    first_row = latex_block_dto.block_first_row or first_row,
    last_row = latex_block_dto.block_last_row or last_row,
    anchor_first_row = has_fences and first_row or nil,
    anchor_last_row = has_fences and last_row
      or keeps_marker and first_row
      or nil,
    prefix = latex_block_dto.marker_prefix,
    generator = latex_picture.generator_for(mod_config.command),
    text = formula,
    key_parts = build_key_parts(font_size),
    options = options,
    scale = function(scale)
      local scaled_size = font_size * scale
      return {
        key_parts = build_key_parts(scaled_size),
        options = vim.tbl_extend('force', options, { font_size = scaled_size }),
      }
    end,
    is_centered = latex_block_dto.is_display and mod_config.center_display_math,
  })
end

return latex_picture
