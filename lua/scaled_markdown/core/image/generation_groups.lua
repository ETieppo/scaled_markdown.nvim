---@class GenerationGroupProps
---@field options table<string, any>
---@field jobs GenerationJobProps[]

---@class generation_groups
local generation_groups = {}

---@param jobs GenerationJobProps[]
---@param build_key fun(options: table<string, any>): string
---@return GenerationGroupProps[]
function generation_groups.group(jobs, build_key)
  ---@type GenerationGroupProps[]
  local groups = {}
  ---@type table<string, GenerationGroupProps>
  local group_by_key = {}
  for _, job in ipairs(jobs) do
    local options = job.options
    local key = build_key(options)
    local group = group_by_key[key]
    if not group then
      group = { options = options, jobs = {} }
      group_by_key[key] = group
      groups[#groups + 1] = group
    end
    group.jobs[#group.jobs + 1] = job
  end
  return groups
end

return generation_groups
