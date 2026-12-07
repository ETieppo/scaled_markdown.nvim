local BORDER_WIDTH = 1

---@class table_column_fitter
local table_column_fitter = {}

---@param column_widths integer[]
---@param width_cap integer
---@return integer
local function measure_capped_total(column_widths, width_cap)
  local total = 0
  for _, column_width in ipairs(column_widths) do
    total = total + math.min(column_width, width_cap)
  end
  return total
end

---@param column_widths integer[]
---@param content_budget integer
---@param min_column_width integer
---@return integer[]
local function shrink_widest_columns(
  column_widths,
  content_budget,
  min_column_width
)
  local width_cap = math.max(unpack(column_widths))
  while
    width_cap > min_column_width
    and measure_capped_total(column_widths, width_cap) > content_budget
  do
    width_cap = width_cap - 1
  end
  local spare_width = content_budget
    - measure_capped_total(column_widths, width_cap)
  ---@type integer[]
  local fitted_widths = {}
  for column_index, column_width in ipairs(column_widths) do
    fitted_widths[column_index] = math.min(column_width, width_cap)
    if column_width > width_cap and spare_width > 0 then
      fitted_widths[column_index] = fitted_widths[column_index] + 1
      spare_width = spare_width - 1
    end
  end
  return fitted_widths
end

---@param column_count integer
---@param cell_padding integer
---@param available_width integer
---@return integer
function table_column_fitter.content_budget(
  column_count,
  cell_padding,
  available_width
)
  return available_width
    - (column_count + 1) * BORDER_WIDTH
    - column_count * cell_padding * 2
end

---@param column_widths integer[]
---@param cell_padding integer
---@param min_column_width integer
---@param available_width integer
---@return integer[]?
function table_column_fitter.fit(
  column_widths,
  cell_padding,
  min_column_width,
  available_width
)
  local column_count = #column_widths
  local content_budget = table_column_fitter.content_budget(
    column_count,
    cell_padding,
    available_width
  )
  if measure_capped_total(column_widths, math.huge) <= content_budget then
    return column_widths
  end
  if content_budget < column_count * min_column_width then return nil end
  return shrink_widest_columns(column_widths, content_budget, min_column_width)
end

return table_column_fitter
