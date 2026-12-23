local table_cell_markup = require 'scaled_markdown.mods.table.table_cell_markup'

local BACKTICK_RUN_PATTERN = '`+'
local SURROUNDING_SPACE = ' '
local ONLY_SPACES_PATTERN = '^ *$'

---@class table_cell_parser
local table_cell_parser = {}

---@param text string
---@param init integer
---@param run_length integer
---@return integer?, integer?
local function find_closing_run(text, init, run_length)
  local run_start, run_end = text:find(BACKTICK_RUN_PATTERN, init)
  while run_start do
    if run_end - run_start + 1 == run_length then return run_start, run_end end
    run_start, run_end = text:find(BACKTICK_RUN_PATTERN, run_end + 1)
  end
  return nil, nil
end

---@param text string
---@param start_index integer
---@param end_index integer
---@return integer, integer
local function strip_surrounding_space(text, start_index, end_index)
  local code_text = text:sub(start_index, end_index)
  local is_wrapped = #code_text >= 2
    and code_text:sub(1, 1) == SURROUNDING_SPACE
    and code_text:sub(-1) == SURROUNDING_SPACE
  if is_wrapped and not code_text:match(ONLY_SPACES_PATTERN) then
    return start_index + 1, end_index - 1
  end
  return start_index, end_index
end

---@param segments TableCellSegmentProps[]
---@return string
local function join_segments(segments)
  ---@type string[]
  local texts = {}
  for index, segment in ipairs(segments) do
    texts[index] = segment.text
  end
  return table.concat(texts)
end

---@param markup TableCellMarkupProps
---@param start_index integer
---@param end_index integer
---@return TableCellDto
function table_cell_parser.parse_range(markup, start_index, end_index)
  local text = markup.text
  ---@type TableCellSegmentProps[]
  local segments = {}
  local plain_start = start_index
  local run_start, run_end = text:find(BACKTICK_RUN_PATTERN, start_index)
  while run_start and run_start <= end_index do
    local closing_start, closing_end = nil, nil
    if not table_cell_markup.is_escaped(markup, run_start) then
      closing_start, closing_end =
        find_closing_run(text, run_end + 1, run_end - run_start + 1)
    end
    if closing_start and closing_end then
      table_cell_markup.append_visible(
        segments,
        markup,
        plain_start,
        run_start - 1,
        false
      )
      local code_start, code_end =
        strip_surrounding_space(text, run_end + 1, closing_start - 1)
      table_cell_markup.append_visible(
        segments,
        markup,
        code_start,
        code_end,
        true
      )
      plain_start = closing_end + 1
      run_start, run_end = text:find(BACKTICK_RUN_PATTERN, plain_start)
    else
      run_start, run_end = text:find(BACKTICK_RUN_PATTERN, run_end + 1)
    end
  end
  table_cell_markup.append_visible(
    segments,
    markup,
    plain_start,
    end_index,
    false
  )
  return { text = join_segments(segments), segments = segments }
end

---@param source_text string
---@return TableCellDto
function table_cell_parser.parse(source_text)
  return table_cell_parser.parse_range(
    table_cell_markup.read(source_text),
    1,
    #source_text
  )
end

return table_cell_parser
