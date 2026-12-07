local MAX_RUNNING = 4

---@class ConversionJobProps
---@field is_wanted fun(): boolean
---@field run fun(on_done: fun())
---@field on_dropped fun()

---@class conversion_queue
local conversion_queue = {}

---@type ConversionJobProps[]
local waiting_jobs = {}
local running_count = 0

function conversion_queue.drain()
  while running_count < MAX_RUNNING and #waiting_jobs > 0 do
    local job = table.remove(waiting_jobs, 1) --[[@as ConversionJobProps]]
    if job.is_wanted() then
      running_count = running_count + 1
      job.run(function()
        running_count = running_count - 1
        vim.schedule(conversion_queue.drain)
      end)
    else
      job.on_dropped()
    end
  end
end

---@param job ConversionJobProps
function conversion_queue.add(job)
  waiting_jobs[#waiting_jobs + 1] = job
  vim.schedule(conversion_queue.drain)
end

return conversion_queue
