local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'

---@class html_element_pairer
local html_element_pairer = {}

---@param open_elements HtmlElementProps[]
---@param name string
---@return integer?
local function find_open_index(open_elements, name)
  for index = #open_elements, 1, -1 do
    if open_elements[index].name == name then return index end
  end
  return nil
end

---@param open_elements HtmlElementProps[]
---@param closing_tag HtmlTagProps
local function close_element(open_elements, closing_tag)
  local open_index =
    find_open_index(open_elements, closing_tag.name --[[@as string]])
  if not open_index then return end
  open_elements[open_index].closing_tag = closing_tag
  for index = #open_elements, open_index, -1 do
    open_elements[index] = nil
  end
end

---@param tags HtmlTagProps[]
---@return HtmlElementProps[]
function html_element_pairer.pair(tags)
  ---@type HtmlElementProps[]
  local elements = {}
  ---@type HtmlElementProps[]
  local open_elements = {}
  for _, tag in ipairs(tags) do
    if tag.kind == HTML_TAG_KIND_ENUM.OPENING then
      ---@type HtmlElementProps
      local element = {
        name = tag.name --[[@as string]],
        opening_tag = tag,
      }
      elements[#elements + 1] = element
      open_elements[#open_elements + 1] = element
    elseif tag.kind == HTML_TAG_KIND_ENUM.SELF_CLOSING then
      elements[#elements + 1] = {
        name = tag.name --[[@as string]],
        opening_tag = tag,
      }
    elseif tag.kind == HTML_TAG_KIND_ENUM.CLOSING then
      close_element(open_elements, tag)
    end
  end
  return elements
end

return html_element_pairer
