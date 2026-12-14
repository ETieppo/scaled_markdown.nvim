local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local CODE_BLOCK_CONFIG_SCHEMA =
  require 'scaled_markdown.mods.code_block.config_schema'
local CODE_BLOCK_QUERY = require 'scaled_markdown.mods.code_block.query'
local DEFAULT_CODE_BLOCK_CONFIG =
  require 'scaled_markdown.mods.code_block.default_config'
local code_block_health = require 'scaled_markdown.mods.code_block.health'
local code_block_render = require 'scaled_markdown.mods.code_block.render'

---@type ModProps
local CODE_BLOCK_MOD = {
  name = 'code_block',
  language = LANGUAGE_ENUM.MARKDOWN,
  query = CODE_BLOCK_QUERY,
  default_config = DEFAULT_CODE_BLOCK_CONFIG,
  config_schema = CODE_BLOCK_CONFIG_SCHEMA,
  render = code_block_render.render,
  check_health = code_block_health.check,
}

return CODE_BLOCK_MOD
