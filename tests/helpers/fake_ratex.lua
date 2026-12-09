local generated_cache_folder = require 'helpers.generated_cache_folder'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local stub = require 'harness.stub'

local OUTPUT_FOLDER_FLAG = '--output-dir'
local OUTPUT_FILE_FORMAT = '%04d.png'
local OK_FORMAT = 'OK %5d %s'
local ERR_FORMAT = 'ERR %4d %s — %s'
local FAILING_MARKER = '\\bad'
local FAILURE_MESSAGE = 'Undefined control sequence: \\bad'
local PICTURE_WIDTH = 40
local PICTURE_HEIGHT = 20
local START_FAILURE_CODE = -1
local CRASH_CODE = 134
local CRASH_MESSAGE = 'Failed to read line: stream did not contain valid UTF-8'

---@class FakeRatexCallProps
---@field command string[]
---@field lines string[]

---@class FakeRatexOptionsProps
---@field fails? fun(line: string): boolean
---@field cannot_start? boolean
---@field crashes? fun(line: string): boolean

---@class fake_ratex
---@field FAILURE_MESSAGE string
---@field CRASH_MESSAGE string
local fake_ratex =
  { FAILURE_MESSAGE = FAILURE_MESSAGE, CRASH_MESSAGE = CRASH_MESSAGE }

---@param command string[]
---@param flag string
---@return string?
function fake_ratex.argument(command, flag)
  for index, argument in ipairs(command) do
    if argument == flag then return command[index + 1] end
  end
  return nil
end

---@param line string
---@return boolean
local function fails_by_default(line)
  return line:find(FAILING_MARKER, 1, true) ~= nil
end

---@param options? FakeRatexOptionsProps
---@return FakeRatexCallProps[]
function fake_ratex.install(options)
  local fails = (options or {}).fails or fails_by_default
  ---@type FakeRatexCallProps[]
  local calls = {}
  stub.replace(
    process_runner,
    'run_async',
    ---@param command string[]
    ---@param process_options vim.SystemOpts
    ---@param on_exit fun(result: vim.SystemCompleted)
    function(command, process_options, on_exit)
      local lines = vim.split(
        process_options.stdin --[[@as string]],
        '\n',
        { trimempty = true }
      )
      calls[#calls + 1] = { command = command, lines = lines }
      if (options or {}).cannot_start then
        on_exit { code = START_FAILURE_CODE, signal = 0 }
        return
      end
      local folder = fake_ratex.argument(command, OUTPUT_FOLDER_FLAG) --[[@as string]]
      ---@type string[]
      local output = {}
      ---@type string[]
      local errors = {}
      local exit_code = 0
      for index, line in ipairs(lines) do
        local crashes = (options or {}).crashes
        if crashes and crashes(line) then
          exit_code = CRASH_CODE
          errors[#errors + 1] = CRASH_MESSAGE
          break
        elseif fails(line) then
          exit_code = 1
          errors[#errors + 1] = ERR_FORMAT:format(index, line, FAILURE_MESSAGE)
        else
          generated_cache_folder.write_png(
            vim.fs.joinpath(folder, OUTPUT_FILE_FORMAT:format(index)),
            PICTURE_WIDTH,
            PICTURE_HEIGHT
          )
          output[#output + 1] = OK_FORMAT:format(index, line)
        end
      end
      on_exit {
        code = exit_code,
        signal = 0,
        stdout = table.concat(output, '\n') .. '\n',
        stderr = table.concat(errors, '\n'),
      }
    end
  )
  return calls
end

return fake_ratex
