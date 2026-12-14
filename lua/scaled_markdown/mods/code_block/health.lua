local diagram_languages =
  require 'scaled_markdown.mods.code_block.diagram_languages'
local executable_health =
  require 'scaled_markdown.core.health.executable_health'
local language_config =
  require 'scaled_markdown.mods.code_block.language_config'

local DIAGRAMS_OFF_FORMAT =
  '%s diagrams turned off (mods.code_block diagram.enabled = false for %s)'
local DIAGRAM_RENDERER_FOUND_FORMAT = "%s diagram renderer '%%s' found"
local DIAGRAM_RENDERER_MISSING_FORMAT =
  "%s diagram renderer '%%s' not found: %s blocks show their source"
---@type table<string, string>
local DIAGRAM_RENDERER_ADVICE_BY_LANGUAGE = {
  mermaid = 'Install mermaid-cli (npm install -g @mermaid-js/mermaid-cli), or set mods.code_block.diagram.command',
}

---@class code_block_health
local code_block_health = {}

---@param mod_config ModConfigProps
function code_block_health.check(mod_config)
  local code_block_config = mod_config --[[@as CodeBlockConfigProps]]
  for _, language in ipairs(diagram_languages.names()) do
    local diagram = language_config.resolve(code_block_config, language).diagram
      or {}
    if diagram.enabled == false then
      vim.health.info(DIAGRAMS_OFF_FORMAT:format(language, language))
    elseif diagram.command then
      executable_health.report(
        diagram.command,
        DIAGRAM_RENDERER_FOUND_FORMAT:format(language),
        DIAGRAM_RENDERER_MISSING_FORMAT:format(language, language),
        DIAGRAM_RENDERER_ADVICE_BY_LANGUAGE[language]
      )
    end
  end
end

return code_block_health
