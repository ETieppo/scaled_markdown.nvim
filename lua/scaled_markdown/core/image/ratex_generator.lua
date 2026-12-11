local cache_key = require 'scaled_markdown.core.cache.cache_key'
local generation_groups = require 'scaled_markdown.core.image.generation_groups'
local ratex_run = require 'scaled_markdown.core.image.ratex_run'

local GENERATOR_NAME = 'ratex'
local GENERATOR_VERSION = '1'
local SETTLE_MS = 20
local RUN_FOLDER_FORMAT = 'run-%d'

---@class RatexBatchProps
---@field command string
---@field folder string
---@field run_count integer
---@field message_by_key table<string, string>

---@class ratex_generator
local ratex_generator = {}

---@param options RatexJobOptionsProps
---@return string
local function build_group_key(options)
  return cache_key.join {
    options.font_size,
    options.color,
    tostring(options.is_inline),
  }
end

---@param batch RatexBatchProps
---@param options RatexJobOptionsProps
---@param jobs GenerationJobProps[]
---@param texts string[]
---@param on_done fun(failure_by_index: table<integer, RatexFailureProps>)
local function run_once(batch, options, jobs, texts, on_done)
  batch.run_count = batch.run_count + 1
  ---@type RatexAttemptProps[]
  local attempts = {}
  for index, job in ipairs(jobs) do
    attempts[index] = { text = texts[index], path = job.path }
  end
  ratex_run.run(
    batch.command,
    options,
    attempts,
    vim.fs.joinpath(batch.folder, RUN_FOLDER_FORMAT:format(batch.run_count)),
    on_done
  )
end

---@param failure_by_index table<integer, RatexFailureProps>
---@return integer[]
local function list_unreported(failure_by_index)
  ---@type integer[]
  local indexes = {}
  for index, failure in pairs(failure_by_index) do
    if failure.is_unreported then indexes[#indexes + 1] = index end
  end
  table.sort(indexes)
  return indexes
end

---@param batch RatexBatchProps
---@param options RatexJobOptionsProps
---@param jobs GenerationJobProps[]
---@param texts string[]
---@param on_done fun(failure_by_index: table<integer, RatexFailureProps>)
local function run_texts(batch, options, jobs, texts, on_done)
  run_once(batch, options, jobs, texts, function(failure_by_index)
    local unreported = #jobs > 1 and list_unreported(failure_by_index) or {}
    ---@param position integer
    local function run_alone(position)
      local index = unreported[position]
      if not index then return on_done(failure_by_index) end
      run_once(
        batch,
        options,
        { jobs[index] },
        { texts[index] },
        function(own_failure_by_index)
          failure_by_index[index] = own_failure_by_index[1]
          run_alone(position + 1)
        end
      )
    end
    run_alone(1)
  end)
end

---@param batch RatexBatchProps
---@param options RatexJobOptionsProps
---@param jobs GenerationJobProps[]
---@param on_done fun()
local function run_plain(batch, options, jobs, on_done)
  if #jobs == 0 then return on_done() end
  ---@type string[]
  local texts = {}
  for index, job in ipairs(jobs) do
    texts[index] = job.text
  end
  run_texts(batch, options, jobs, texts, function(failure_by_index)
    for index, failure in pairs(failure_by_index) do
      batch.message_by_key[jobs[index].key] = failure.message
    end
    on_done()
  end)
end

---@param batch RatexBatchProps
---@param group GenerationGroupProps
---@param on_done fun()
local function run_group(batch, group, on_done)
  ---@type string[]
  local texts = {}
  for index, job in ipairs(group.jobs) do
    texts[index] = job.options.colored_text or job.text
  end
  run_texts(batch, group.options, group.jobs, texts, function(failure_by_index)
    ---@type GenerationJobProps[]
    local retried_jobs = {}
    for index, job in ipairs(group.jobs) do
      local failure = failure_by_index[index]
      if failure and failure.is_formula_error and job.options.colored_text then
        retried_jobs[#retried_jobs + 1] = job
      elseif failure then
        batch.message_by_key[job.key] = failure.message
      end
    end
    run_plain(batch, group.options, retried_jobs, on_done)
  end)
end

---@param batch RatexBatchProps
---@param groups GenerationGroupProps[]
---@param group_index integer
---@param on_done fun(message_by_key: table<string, string>)
local function run_groups(batch, groups, group_index, on_done)
  local group = groups[group_index]
  if not group then return on_done(batch.message_by_key) end
  run_group(
    batch,
    group,
    function() run_groups(batch, groups, group_index + 1, on_done) end
  )
end

---@param command string
---@return PictureGeneratorProps
function ratex_generator.new(command)
  return {
    name = GENERATOR_NAME,
    version = GENERATOR_VERSION,
    settle_ms = SETTLE_MS,
    run = function(jobs, on_done)
      if #jobs == 0 then return on_done {} end
      ---@type RatexBatchProps
      local batch = {
        command = command,
        folder = vim.fs.dirname(jobs[1].path),
        run_count = 0,
        message_by_key = {},
      }
      run_groups(
        batch,
        generation_groups.group(jobs, build_group_key),
        1,
        on_done
      )
    end,
  }
end

return ratex_generator
