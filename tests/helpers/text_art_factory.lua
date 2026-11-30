---@class text_art_factory
local text_art_factory = {}

---@param text string
---@return TextArtProps
function text_art_factory.single_line(text) return { lines = { text } } end

return text_art_factory
