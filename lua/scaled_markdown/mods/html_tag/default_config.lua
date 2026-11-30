local DEFAULT_HTML_CONFIG =
  require 'scaled_markdown.core.html.html_default_config'

---@type HtmlTagConfigProps
local DEFAULT_HTML_TAG_CONFIG = vim.deepcopy(DEFAULT_HTML_CONFIG) --[[@as HtmlTagConfigProps]]

return DEFAULT_HTML_TAG_CONFIG
