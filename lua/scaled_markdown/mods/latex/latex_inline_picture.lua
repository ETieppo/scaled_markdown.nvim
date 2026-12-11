local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local inline_picture = require 'scaled_markdown.core.image.inline_picture'
local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'
local latex_formula_line =
  require 'scaled_markdown.mods.latex.latex_formula_line'
local latex_picture = require 'scaled_markdown.mods.latex.latex_picture'
local latex_picture_colors =
  require 'scaled_markdown.mods.latex.latex_picture_colors'
local latex_symbol_colorizer =
  require 'scaled_markdown.mods.latex.latex_symbol_colorizer'
local node_ancestors = require 'scaled_markdown.core.parser.node_ancestors'

local STRUT_FORMAT = '\\rule[-%gem]{0em}{%gem}'
local KEY_LABEL = 'inline'
local UNCOLORED_KEY = ''
local LAST_ON_ITS_COLUMN_PRIORITY = 65535
---@type table<string, boolean>
local DRAWN_ELSEWHERE_NODE_TYPES = {
  atx_heading = true,
  setext_heading = true,
  pipe_table = true,
}

---@class latex_inline_picture
local latex_inline_picture = {}

---@param buf integer
---@param source string
---@param mod_config LatexConfigProps
---@param options? InlinePictureOptionsProps
---@return ImageSourceProps|false|nil
function latex_inline_picture.request(buf, source, mod_config, options)
  if not latex_picture.is_wanted(mod_config) then return nil end
  local formula = latex_formula_line.build(source)
  if formula == '' then return nil end
  local colors = options and { base = options.color, by_class = {} }
    or latex_picture_colors.resolve(mod_config)
  local font_size = options and options.font_size or latex_picture.font_size()
  local row_height = 1 / latex_picture.FONT_SIZE_PER_CELL_HEIGHT
  local strut = STRUT_FORMAT:format(
    options and options.strut_depth or mod_config.baseline * row_height,
    options and options.strut_height or row_height
  )
  local colored_formula =
    latex_symbol_colorizer.colorize(formula, colors, false)
  local colored_text = colored_formula and strut .. colored_formula
  ---@type RatexJobOptionsProps
  local job_options = {
    font_size = font_size,
    color = colors.base,
    is_inline = true,
    colored_text = colored_text,
  }
  return (
    generated_picture.request {
      buf = buf,
      generator = latex_picture.generator_for(mod_config.command),
      text = strut .. formula,
      key_parts = {
        KEY_LABEL,
        tostring(font_size),
        colors.base,
        colored_text or UNCOLORED_KEY,
      },
      options = job_options,
    }
  )
end

---@param buf integer
---@param row integer
---@param col integer
---@return boolean
local function is_drawn_elsewhere(buf, row, col)
  local node = vim.treesitter.get_node {
    bufnr = buf,
    pos = { row, col },
    lang = LANGUAGE_ENUM.MARKDOWN,
    ignore_injections = true,
  }
  return node_ancestors.has_any_of_types(node, DRAWN_ELSEWHERE_NODE_TYPES)
end

---@param latex_block_dto LatexBlockProps
---@param context_dto RenderContextProps<LatexConfigProps>
---@return ImageArtProps?
local function load(latex_block_dto, context_dto)
  local slice = latex_block_dto.row_slices[1]
  if
    #latex_block_dto.row_slices > 1
    or not concealed_columns.is_concealing(context_dto.win)
    or not image_service.is_available()
    or inline_picture_wrap.is_split(context_dto.win, slice.row, slice.start_col)
    or is_drawn_elsewhere(context_dto.buf, slice.row, slice.start_col)
  then
    return nil
  end
  local source = latex_inline_picture.request(
    context_dto.buf,
    latex_block_dto.source,
    context_dto.mod_config
  )
  return inline_picture.load(
    context_dto.buf,
    source,
    context_dto.text_area_width
  )
end

---@param latex_block_dto LatexBlockProps
---@param context_dto RenderContextProps<LatexConfigProps>
---@return boolean
function latex_inline_picture.render(latex_block_dto, context_dto)
  local art = load(latex_block_dto, context_dto)
  if not art then return false end
  local slice = latex_block_dto.row_slices[1]
  concealed_range.hide(
    context_dto.writer,
    slice.row,
    slice.start_col,
    slice.row,
    slice.end_col
  )
  inline_virtual_text.add(
    context_dto.writer,
    slice.row,
    slice.start_col,
    (' '):rep(art.columns),
    CORE_CONSTANTS.PADDING_HIGHLIGHT,
    LAST_ON_ITS_COLUMN_PRIORITY
  )
  image_placement_registry.add(context_dto.buf, {
    row = slice.row,
    col = slice.start_col,
    image_id = art.positioned_image_id,
    is_inline = true,
    hides_source = true,
  })
  return true
end

return latex_inline_picture
