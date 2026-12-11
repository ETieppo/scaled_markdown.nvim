local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'

local WORK_FILES = numbered_files.define('picture', 'png')
local MISSING_PICTURE_MESSAGE = 'no picture was written'

---@class GenerationJobProps
---@field key string
---@field text string
---@field options table<string, any>
---@field path string

---@class PictureGeneratorProps
---@field name string
---@field version string
---@field settle_ms integer
---@field run fun(jobs: GenerationJobProps[], on_done: fun(message_by_key: table<string, string>))

---@class GenerationRequestProps
---@field key string
---@field text string
---@field options table<string, any>
---@field is_wanted fun(): boolean
---@field on_done fun(message: string?)

---@class GeneratorStateProps
---@field waiting GenerationRequestProps[]
---@field is_running boolean
---@field is_pruned boolean
---@field settle_count integer

---@class generation_queue
local generation_queue = {}

---@type table<string, GeneratorStateProps>
local states_by_generator = {}

---@param generator PictureGeneratorProps
---@return GeneratorStateProps
local function state_of(generator)
  local state = states_by_generator[generator.name]
  if not state then
    state = {
      waiting = {},
      is_running = false,
      is_pruned = false,
      settle_count = 0,
    }
    states_by_generator[generator.name] = state
  end
  return state
end

---@param state GeneratorStateProps
---@return GenerationRequestProps[]
local function take_wanted(state)
  ---@type GenerationRequestProps[]
  local wanted = {}
  for _, request in ipairs(state.waiting) do
    if request.is_wanted() then
      wanted[#wanted + 1] = request
    else
      request.on_done(nil)
    end
  end
  state.waiting = {}
  return wanted
end

---@param requests GenerationRequestProps[]
---@param folder string
---@return GenerationJobProps[]
local function build_jobs(requests, folder)
  ---@type GenerationJobProps[]
  local jobs = {}
  for index, request in ipairs(requests) do
    jobs[index] = {
      key = request.key,
      text = request.text,
      options = request.options,
      path = numbered_files.path(WORK_FILES, folder, index),
    }
  end
  return jobs
end

---@param generator PictureGeneratorProps
---@param state GeneratorStateProps
local function prune_once(generator, state)
  if state.is_pruned then return end
  state.is_pruned = true
  generated_cache.prune(generator.name)
end

---@param generator PictureGeneratorProps
local function drain(generator)
  local state = state_of(generator)
  if state.is_running then return end
  local requests = take_wanted(state)
  if #requests == 0 then return end
  state.is_running = true
  ---@type string?
  local folder = nil
  ---@type GenerationJobProps[]
  local jobs = {}
  local is_finished = false

  ---@param message_by_key table<string, string>
  ---@param start_message? string
  local function finish(message_by_key, start_message)
    if is_finished then return end
    is_finished = true
    for index, request in ipairs(requests) do
      local message = start_message or message_by_key[request.key]
      local is_kept = not message
        and generated_cache.keep(jobs[index].path, generator.name, request.key)
      request.on_done(
        not is_kept and (message or MISSING_PICTURE_MESSAGE) or nil
      )
    end
    if folder then temporary_directory.remove(folder) end
    prune_once(generator, state)
    state.is_running = false
    drain(generator)
  end

  local is_started, start_message = pcall(function()
    folder = generated_cache.create_work_folder(generator.name)
    jobs = build_jobs(requests, folder)
    generator.run(jobs, vim.schedule_wrap(finish))
  end)
  if not is_started then finish({}, tostring(start_message)) end
end

---@param generator PictureGeneratorProps
---@param request GenerationRequestProps
function generation_queue.add(generator, request)
  local state = state_of(generator)
  state.waiting[#state.waiting + 1] = request
  state.settle_count = state.settle_count + 1
  local settle_count = state.settle_count
  vim.defer_fn(function()
    if state.settle_count == settle_count then drain(generator) end
  end, generator.settle_ms)
end

return generation_queue
