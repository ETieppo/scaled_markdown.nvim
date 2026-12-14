local LATEX_RENDERER_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_renderer_enum'
local executable_health =
  require 'scaled_markdown.core.health.executable_health'

local TEXT_RENDERER_MESSAGE =
  "math pictures off (latex.renderer = 'text'): math is drawn as text"
local COMMAND_FOUND_FORMAT =
  "RaTeX command '%s' found: display math is drawn as pictures"
local COMMAND_MISSING_FORMAT =
  "RaTeX command '%s' not found: math is drawn as text"
local COMMAND_ADVICE =
  "Install RaTeX's `render` binary on PATH as `ratex-render`, or set latex.command to its path"

---@class latex_health
local latex_health = {}

---@param mod_config ModConfigProps
function latex_health.check(mod_config)
  local latex_config = mod_config --[[@as LatexConfigProps]]
  if latex_config.renderer == LATEX_RENDERER_ENUM.TEXT then
    vim.health.info(TEXT_RENDERER_MESSAGE)
    return
  end
  if latex_config.renderer == LATEX_RENDERER_ENUM.PICTURE then
    executable_health.report(
      latex_config.command,
      COMMAND_FOUND_FORMAT,
      COMMAND_MISSING_FORMAT,
      COMMAND_ADVICE
    )
  else
    executable_health.report_optional(
      latex_config.command,
      COMMAND_FOUND_FORMAT,
      COMMAND_MISSING_FORMAT
    )
  end
end

return latex_health
