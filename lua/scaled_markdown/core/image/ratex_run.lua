local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local ratex_output = require 'scaled_markdown.core.image.ratex_output'

local TIMEOUT_MS = 10000
local OUTPUT_FILE_FORMAT = '%04d.png'
local LINE_SEPARATOR = '\n'
local LINE_BREAK_PATTERN = '%s*[\r\n]+%s*'
local SKIPPED_LINE_PATTERN = '^[#%%]'
---@type string[]
local LEADING_SPACE_PATTERNS = {
  '^%s+',
  '^\194[\133\160]',
  '^\225\154\128',
  '^\226\128[\128-\138\168\169\175]',
  '^\226\129\159',
  '^\227\128\128',
}
local EMPTY_GROUP = '{}'
local PADDING = '0'
local TRANSPARENT = 'transparent'
local INLINE_FLAG = '--inline'
local NOT_STARTED_FORMAT = "'%s' could not be started"
local EXIT_CODE_FORMAT = "'%s' exited with code %d"
local NO_RESULT_FORMAT = "'%s' reported no result for this formula"
local START_FAILURE_CODE = -1

---@class ratex_run
local ratex_run = {}

---@param line string
---@return string
local function strip_leading_space(line)
  local stripped = line
  local is_stripping = true
  while is_stripping do
    is_stripping = false
    for _, pattern in ipairs(LEADING_SPACE_PATTERNS) do
      local rest, count = stripped:gsub(pattern, '')
      stripped = rest
      is_stripping = is_stripping or count > 0
    end
  end
  return stripped
end

---@param text string
---@return string
function ratex_run.to_line(text)
  local line = vim.trim((text:gsub(LINE_BREAK_PATTERN, ' ')))
  local content = strip_leading_space(line)
  if content == '' or content:match(SKIPPED_LINE_PATTERN) then
    return EMPTY_GROUP .. line
  end
  return line
end

---@param command string
---@param options RatexJobOptionsProps
---@param output_folder string
---@return string[]
local function build_command(command, options, output_folder)
  ---@type string[]
  local arguments = {
    command,
    '--output-dir',
    output_folder,
    '--font-size',
    tostring(options.font_size),
    '--padding',
    PADDING,
    '--color',
    options.color,
    '--background-color',
    TRANSPARENT,
  }
  if options.is_inline then arguments[#arguments + 1] = INLINE_FLAG end
  return arguments
end

---@param command string
---@param result vim.SystemCompleted
---@return string
local function describe_process_failure(command, result)
  if result.code == START_FAILURE_CODE then
    return NOT_STARTED_FORMAT:format(command)
  end
  local stderr = ratex_output.remainder(result.stderr or '')
  if stderr ~= '' then return stderr end
  if result.code ~= 0 then
    return EXIT_CODE_FORMAT:format(command, result.code)
  end
  return NO_RESULT_FORMAT:format(command)
end

---@param command string
---@param options RatexJobOptionsProps
---@param attempts RatexAttemptProps[]
---@param output_folder string
---@param on_done fun(failure_by_index: table<integer, RatexFailureProps>)
function ratex_run.run(command, options, attempts, output_folder, on_done)
  ---@type string[]
  local lines = {}
  for index, attempt in ipairs(attempts) do
    lines[index] = ratex_run.to_line(attempt.text)
  end
  process_runner.run_async(
    build_command(command, options, output_folder),
    {
      stdin = table.concat(lines, LINE_SEPARATOR) .. LINE_SEPARATOR,
      text = true,
      timeout = TIMEOUT_MS,
    },
    vim.schedule_wrap(
      ---@param result vim.SystemCompleted
      function(result)
        local result_by_index = ratex_output.parse(
          (result.stdout or '') .. LINE_SEPARATOR .. (result.stderr or ''),
          lines
        )
        ---@type table<integer, RatexFailureProps>
        local failure_by_index = {}
        for index, attempt in ipairs(attempts) do
          local line_result = result_by_index[index]
          if line_result == true then
            vim.uv.fs_rename(
              vim.fs.joinpath(output_folder, OUTPUT_FILE_FORMAT:format(index)),
              attempt.path
            )
          elseif line_result then
            failure_by_index[index] =
              { message = line_result, is_formula_error = true }
          else
            failure_by_index[index] = {
              message = describe_process_failure(command, result),
              is_formula_error = false,
              is_unreported = result.code ~= START_FAILURE_CODE or nil,
            }
          end
        end
        on_done(failure_by_index)
      end
    )
  )
end

return ratex_run
