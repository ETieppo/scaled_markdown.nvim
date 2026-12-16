local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local art_lines_parser =
  require 'scaled_markdown.core.text_art.art_lines_parser'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

local END_OF_OPTIONS = '--'
local NO_BREAK_SPACE = '\u{A0}'
local SPACE = ' '

---@class figure_font_renderer
local figure_font_renderer = {}

---@param command_props FigureFontCommandProps
---@param text string
---@param style_props TextArtStyleProps
---@param width integer
---@return string[]
local function build_command(command_props, text, style_props, width)
  return {
    command_props.executable,
    command_props.font_flag,
    style_props.font,
    command_props.width_flag,
    tostring(width),
    END_OF_OPTIONS,
    (text:gsub(NO_BREAK_SPACE, SPACE)),
  }
end

---@param result vim.SystemCompleted
---@return TextArtProps?
local function parse_result(result)
  if result.code ~= 0 then return nil end
  return art_lines_parser.to_result(
    art_lines_parser.trim_blank_edges(
      art_lines_parser.split_lines(result.stdout)
    )
  )
end

---@param command_props FigureFontCommandProps
---@return TextArtRendererProps
function figure_font_renderer.new(command_props)
  ---@type TextArtRendererProps
  local renderer = {
    is_available = function()
      return executable_lookup.exists(command_props.executable)
    end,
    render_async = function(text, style_props, width, on_done)
      process_runner.run_async(
        build_command(command_props, text, style_props, width),
        { text = true, timeout = CORE_CONSTANTS.TEXT_ART_TIMEOUT_MS },
        ---@param result vim.SystemCompleted
        function(result) on_done(parse_result(result)) end
      )
    end,
  }
  return renderer
end

return figure_font_renderer
