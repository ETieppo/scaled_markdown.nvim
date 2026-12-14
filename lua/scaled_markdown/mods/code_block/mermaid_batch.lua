local FENCE_FORMAT = '```mermaid\n%s\n```\n'
local FENCE_SEPARATOR = '\n'
local FENCE_PATTERN = '[`:][`:][`:]'
local OUTPUT_NAME = 'diagrams'
local OUTPUT_FORMAT = '%s.md'
local PICTURE_FORMAT = '%s-%d.png'
local MIN_BATCH_SIZE = 2

---@class mermaid_batch
local mermaid_batch = {}

---@param text string
---@return boolean
local function can_join(text) return not text:find(FENCE_PATTERN) end

---@param jobs GenerationJobProps[]
---@return GenerationJobProps[] batch_jobs
---@return GenerationJobProps[] single_jobs
function mermaid_batch.partition(jobs)
  ---@type GenerationJobProps[]
  local batch_jobs = {}
  ---@type GenerationJobProps[]
  local single_jobs = {}
  for _, job in ipairs(jobs) do
    local list = can_join(job.text) and batch_jobs or single_jobs
    list[#list + 1] = job
  end
  if #batch_jobs < MIN_BATCH_SIZE then return {}, jobs end
  return batch_jobs, single_jobs
end

---@param jobs GenerationJobProps[]
---@return string
function mermaid_batch.build_markdown(jobs)
  ---@type string[]
  local fences = {}
  for index, job in ipairs(jobs) do
    fences[index] = FENCE_FORMAT:format(job.text)
  end
  return table.concat(fences, FENCE_SEPARATOR)
end

---@param folder string
---@return string
function mermaid_batch.output(folder)
  return vim.fs.joinpath(folder, OUTPUT_FORMAT:format(OUTPUT_NAME))
end

---@param folder string
---@param index integer
---@return string
function mermaid_batch.picture(folder, index)
  return vim.fs.joinpath(folder, PICTURE_FORMAT:format(OUTPUT_NAME, index))
end

return mermaid_batch
