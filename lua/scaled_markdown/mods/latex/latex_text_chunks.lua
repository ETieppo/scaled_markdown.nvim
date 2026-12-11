local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local latex_highlight = require 'scaled_markdown.mods.latex.highlight'
local latex_symbol_highlighter =
  require 'scaled_markdown.mods.latex.latex_symbol_highlighter'

---@class latex_text_chunks
local latex_text_chunks = {}

---@param padding_width integer
---@param text string
---@param mod_config LatexConfigProps
---@return [string, string][]
function latex_text_chunks.build(padding_width, text, mod_config)
  ---@type [string, string][]
  local chunks = {}
  if padding_width > 0 then
    chunks[1] = { string.rep(' ', padding_width), latex_highlight.GROUPS.MATH }
  end
  if mod_config.highlight_symbols then
    vim.list_extend(chunks, latex_symbol_highlighter.to_chunks(text))
  else
    chunks[#chunks + 1] = { text, latex_highlight.GROUPS.MATH }
  end
  for _, chunk in ipairs(chunks) do
    chunk[2] = highlight_override.group(chunk[2], mod_config)
  end
  return chunks
end

return latex_text_chunks
