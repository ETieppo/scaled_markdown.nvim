local window_geometry = require 'scaled_markdown.core.render.window_geometry'

---@class SharedTextAreaProps
---@field width integer
---@field height integer

---@class shared_text_area
local shared_text_area = {}

---@param context_dto RenderContextProps<ModConfigProps>
---@return SharedTextAreaProps
function shared_text_area.resolve(context_dto)
  local area = {
    width = context_dto.text_area_width,
    height = vim.api.nvim_win_get_height(context_dto.win),
  }
  local tabpage = vim.api.nvim_win_get_tabpage(context_dto.win)
  for _, win in ipairs(vim.fn.win_findbuf(context_dto.buf)) do
    if vim.api.nvim_win_get_tabpage(win) == tabpage then
      area.width = math.min(area.width, window_geometry.text_area_width(win))
      area.height = math.min(area.height, vim.api.nvim_win_get_height(win))
    end
  end
  return area
end

return shared_text_area
