local ROOT_NAME = 'mods.code_block'
local LANGUAGE_NAME_FORMAT = 'mods.code_block.%s.%s'

---@class code_block_language_config
---@field CONTAINER string
---@field UNKNOWN_LANGUAGE string
local language_config = {
  CONTAINER = 'languages',
  UNKNOWN_LANGUAGE = 'unknown',
}

---@param mod_config CodeBlockConfigProps
---@param language? string
---@return CodeBlockLanguageProps
function language_config.resolve(mod_config, language)
  if not language or language == '' then return mod_config end
  local languages = mod_config.languages or {}
  return languages[language:lower()]
    or languages[language_config.UNKNOWN_LANGUAGE]
    or mod_config
end

---@param mod_config CodeBlockConfigProps
---@param visit fun(name: string, language_props: CodeBlockLanguageProps)
function language_config.visit_all(mod_config, visit)
  visit(ROOT_NAME, mod_config)
  for language, language_props in pairs(mod_config.languages or {}) do
    visit(
      LANGUAGE_NAME_FORMAT:format(language_config.CONTAINER, language),
      language_props
    )
  end
end

return language_config
