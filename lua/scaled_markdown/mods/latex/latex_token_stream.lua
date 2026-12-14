---@class latex_token_stream
local latex_token_stream = {}

---@param stream LatexTokenStreamProps
---@return LatexTokenProps?
function latex_token_stream.peek(stream) return stream.tokens[stream.index] end

---@param stream LatexTokenStreamProps
---@return LatexTokenProps
function latex_token_stream.advance(stream)
  local token = stream.tokens[stream.index]
  stream.index = stream.index + 1
  return token
end

return latex_token_stream
