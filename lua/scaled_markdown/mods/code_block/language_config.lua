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

return language_config
