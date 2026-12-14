local YIELD_DELAY_MS = 0

---@class text_art_job_queue
local text_art_job_queue = {}

---@type TextArtJobProps[]
local queued_jobs = {}
local is_draining = false

local function run_next_job()
  local job = table.remove(queued_jobs, 1)
  if not job then
    is_draining = false
    return
  end
  local ok, art = pcall(job.render)
  job.on_done(ok and art or nil)
  vim.defer_fn(run_next_job, YIELD_DELAY_MS)
end

---@param render fun(): TextArtProps?
---@param on_done fun(art: TextArtProps?)
function text_art_job_queue.enqueue(render, on_done)
  queued_jobs[#queued_jobs + 1] = { render = render, on_done = on_done }
  if is_draining then return end
  is_draining = true
  vim.defer_fn(run_next_job, YIELD_DELAY_MS)
end

---@param render fun(text: string, style_props: TextArtStyleProps, width: integer): TextArtProps?
---@return fun(text: string, style_props: TextArtStyleProps, width: integer, on_done: fun(art: TextArtProps?))
function text_art_job_queue.async_renderer(render)
  return function(text, style_props, width, on_done)
    text_art_job_queue.enqueue(
      function() return render(text, style_props, width) end,
      on_done
    )
  end
end

return text_art_job_queue
