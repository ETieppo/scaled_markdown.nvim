local STOP_SIGNAL = 'sigterm'
local STOP_TIMEOUT_MS = 500
local TIMEOUT_EXIT_CODE = 124

---@type vim.SystemCompleted
local FAILED_PROCESS_RESULT =
  { code = -1, signal = 0, stdout = nil, stderr = nil }

---@class process_runner
---@field TIMEOUT_EXIT_CODE integer
local process_runner = { TIMEOUT_EXIT_CODE = TIMEOUT_EXIT_CODE }

---@type table<vim.SystemObj, true>
local running_processes = {}
local is_stopped = false

---@param command string[]
---@param process_options vim.SystemOpts
---@param on_exit fun(result: vim.SystemCompleted)
function process_runner.run_async(command, process_options, on_exit)
  if is_stopped then return end
  ---@type vim.SystemObj?
  local process = nil
  local ok, started_process = pcall(
    vim.system,
    command,
    process_options,
    ---@param result vim.SystemCompleted
    function(result)
      if process then running_processes[process] = nil end
      if not is_stopped then on_exit(result) end
    end
  )
  if not ok then
    on_exit(FAILED_PROCESS_RESULT)
    return
  end
  process = started_process
  running_processes[process] = true
end

---@param command string[]
---@param process_options vim.SystemOpts
---@param timeout_ms integer
---@return vim.SystemCompleted
function process_runner.run_sync(command, process_options, timeout_ms)
  local ok, process = pcall(vim.system, command, process_options)
  if not ok then return FAILED_PROCESS_RESULT end
  return process:wait(timeout_ms)
end

function process_runner.stop_all()
  is_stopped = true
  local processes = vim.tbl_keys(running_processes)
  for _, process in ipairs(processes) do
    pcall(process.kill, process, STOP_SIGNAL)
  end
  local deadline = vim.uv.now() + STOP_TIMEOUT_MS
  for _, process in ipairs(processes) do
    vim.uv.update_time()
    process:wait(math.max(0, deadline - vim.uv.now()))
  end
end

return process_runner
