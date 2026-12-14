local cache_key = require 'scaled_markdown.core.cache.cache_key'
local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local generation_groups = require 'scaled_markdown.core.image.generation_groups'
local mermaid_batch = require 'scaled_markdown.mods.code_block.mermaid_batch'
local mermaid_command =
  require 'scaled_markdown.mods.code_block.mermaid_command'
local mermaid_error = require 'scaled_markdown.mods.code_block.mermaid_error'
local mermaid_work_files =
  require 'scaled_markdown.mods.code_block.mermaid_work_files'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

local NAME = 'mermaid'
local VERSION = '1'
local SETTLE_MS = 300
local TIMEOUT_MS = 60000
local SINGLE_CONCURRENCY = 3
local BATCH_INPUT_FORMAT = 'batch-%d.md'
local BATCH_FOLDER_FORMAT = 'batch-%d'
local SINGLE_INPUT_EXTENSION = '.mmd'
local ROOT_MODIFIER = ':r'
local PARENTS_FLAG = 'p'

---@class mermaid_generator
---@field GENERATOR PictureGeneratorProps
local mermaid_generator = {}

---@param command string[]
---@param input string
---@param on_exit fun(result: vim.SystemCompleted)
local function run_process(command, input, on_exit)
  process_runner.run_async(
    command,
    { text = true, timeout = TIMEOUT_MS, cwd = vim.fs.dirname(input) },
    vim.schedule_wrap(on_exit)
  )
end

---@param options MermaidOptionsProps
---@return string
local function build_group_key(options)
  return cache_key.join {
    options.command,
    options.puppeteer_config or '',
    options.mermaid_config,
    tostring(options.scale),
  }
end

---@param jobs GenerationJobProps[]
---@param files MermaidRunFilesProps
---@param message_by_key table<string, string>
---@param on_done fun()
local function run_singles(jobs, files, message_by_key, on_done)
  local started_count = 0
  local running_count = 0
  local is_done = false

  ---@param job GenerationJobProps
  ---@param on_finished fun()
  local function start(job, on_finished)
    local input = vim.fn.fnamemodify(job.path, ROOT_MODIFIER)
      .. SINGLE_INPUT_EXTENSION
    local write_message = mermaid_work_files.write(input, job.text)
    if write_message then
      message_by_key[job.key] = write_message
      return
    end
    running_count = running_count + 1
    run_process(
      mermaid_command.build_single(files, input, job.path),
      input,
      function(result)
        if result.code ~= 0 then
          message_by_key[job.key] =
            mermaid_error.describe(files.command, result, TIMEOUT_MS)
        end
        running_count = running_count - 1
        on_finished()
      end
    )
  end

  local function start_more()
    while running_count < SINGLE_CONCURRENCY and started_count < #jobs do
      started_count = started_count + 1
      start(jobs[started_count], start_more)
    end
    if is_done or running_count > 0 or started_count < #jobs then return end
    is_done = true
    on_done()
  end

  start_more()
end

---@param jobs GenerationJobProps[]
---@param files MermaidRunFilesProps
---@param folder string
---@param group_index integer
---@param on_done fun(missing_jobs: GenerationJobProps[])
local function run_batch(jobs, files, folder, group_index, on_done)
  local input = vim.fs.joinpath(folder, BATCH_INPUT_FORMAT:format(group_index))
  local output_folder =
    vim.fs.joinpath(folder, BATCH_FOLDER_FORMAT:format(group_index))
  vim.fn.mkdir(output_folder, PARENTS_FLAG)
  if mermaid_work_files.write(input, mermaid_batch.build_markdown(jobs)) then
    on_done(jobs)
    return
  end
  run_process(
    mermaid_command.build_batch(
      files,
      input,
      mermaid_batch.output(output_folder)
    ),
    input,
    function()
      if vim.uv.fs_stat(mermaid_batch.picture(output_folder, #jobs + 1)) then
        on_done(jobs)
        return
      end
      ---@type GenerationJobProps[]
      local missing_jobs = {}
      for index, job in ipairs(jobs) do
        if
          not generated_cache.move(
            mermaid_batch.picture(output_folder, index),
            job.path
          )
        then
          missing_jobs[#missing_jobs + 1] = job
        end
      end
      on_done(missing_jobs)
    end
  )
end

---@param group GenerationGroupProps
---@param folder string
---@param group_index integer
---@param message_by_key table<string, string>
---@param on_done fun()
local function run_group(group, folder, group_index, message_by_key, on_done)
  local files, message = mermaid_work_files.write_configs(
    group.options --[[@as MermaidOptionsProps]],
    folder,
    group_index
  )
  if not files then
    for _, job in ipairs(group.jobs) do
      message_by_key[job.key] = message --[[@as string]]
    end
    on_done()
    return
  end
  local batch_jobs, single_jobs = mermaid_batch.partition(group.jobs)
  if #batch_jobs == 0 then
    run_singles(single_jobs, files, message_by_key, on_done)
    return
  end
  run_batch(
    batch_jobs,
    files,
    folder,
    group_index,
    function(missing_jobs)
      run_singles(
        vim.list_extend(missing_jobs, single_jobs),
        files,
        message_by_key,
        on_done
      )
    end
  )
end

---@param jobs GenerationJobProps[]
---@param on_done fun(message_by_key: table<string, string>)
local function run(jobs, on_done)
  ---@type table<string, string>
  local message_by_key = {}
  local groups = generation_groups.group(jobs, build_group_key)
  local folder = vim.fs.dirname(jobs[1].path)
  local group_index = 0
  local function run_next_group()
    group_index = group_index + 1
    local group = groups[group_index]
    if not group then
      on_done(message_by_key)
      return
    end
    run_group(group, folder, group_index, message_by_key, run_next_group)
  end
  run_next_group()
end

mermaid_generator.GENERATOR = {
  name = NAME,
  version = VERSION,
  settle_ms = SETTLE_MS,
  run = run,
}

return mermaid_generator
