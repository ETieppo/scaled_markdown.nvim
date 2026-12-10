local MAX_RUNNING = 4

---@class ConversionJobProps
---@field is_wanted fun(): boolean
---@field run fun(on_done: fun())
---@field on_dropped fun()

---@class ConversionQueueProps
---@field add fun(job: ConversionJobProps)

---@class conversion_queue
local conversion_queue = {}

---@param max_running integer
---@return ConversionQueueProps
function conversion_queue.new(max_running)
  ---@type ConversionJobProps[]
  local waiting_jobs = {}
  local running_count = 0

  local function drain()
    while running_count < max_running and #waiting_jobs > 0 do
      local job = table.remove(waiting_jobs, 1) --[[@as ConversionJobProps]]
      if job.is_wanted() then
        running_count = running_count + 1
        job.run(function()
          running_count = running_count - 1
          vim.schedule(drain)
        end)
      else
        job.on_dropped()
      end
    end
  end

  ---@type ConversionQueueProps
  return {
    add = function(job)
      waiting_jobs[#waiting_jobs + 1] = job
      vim.schedule(drain)
    end,
  }
end

conversion_queue.add = conversion_queue.new(MAX_RUNNING).add

return conversion_queue
