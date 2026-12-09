local LATEX_RENDERER_ENUM =
  require 'scaled_markdown.mods.latex.latex_renderer_enum'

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
  local command = latex_config.command
  if vim.fn.executable(command) == 1 then
    vim.health.ok(COMMAND_FOUND_FORMAT:format(command))
  elseif latex_config.renderer == LATEX_RENDERER_ENUM.PICTURE then
    vim.health.warn(COMMAND_MISSING_FORMAT:format(command), COMMAND_ADVICE)
  else
    vim.health.info(COMMAND_MISSING_FORMAT:format(command))
  end
end

return latex_health
