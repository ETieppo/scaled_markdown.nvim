local DEFAULT_HTML_CONFIG =
  require 'scaled_markdown.core.html.html_default_config'

---@type HtmlBlockConfigProps
local DEFAULT_HTML_BLOCK_CONFIG = vim.deepcopy(DEFAULT_HTML_CONFIG) --[[@as HtmlBlockConfigProps]]

return DEFAULT_HTML_BLOCK_CONFIG
