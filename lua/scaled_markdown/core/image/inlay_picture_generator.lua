local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local magick_source = require 'scaled_markdown.core.image.magick_source'

local GENERATOR_NAME = 'inlay'
local GENERATOR_VERSION = '1'
local SETTLE_MS = 20
local TRANSPARENT = 'none'
local OUTPUT_PREFIX = 'png32:'
local BELOW_BASELINE_FORMAT = '0x%d'

---@class InlayPictureJobOptionsProps
---@field source ImageSourceProps
---@field width integer
---@field height integer
---@field depth integer

---@param job GenerationJobProps
---@return string[]
local function build_command(job)
  ---@type InlayPictureJobOptionsProps
  local options = job.options
  local command = magick_source.read_at_shown_size(options.source, {
    source_key = job.key,
    is_filled = true,
    width = options.width,
    height = options.height,
  }, TRANSPARENT)
  return vim.list_extend(command, {
    '-gravity',
    'south',
    '-splice',
    BELOW_BASELINE_FORMAT:format(options.depth),
    OUTPUT_PREFIX .. job.path,
  })
end

---@param jobs GenerationJobProps[]
---@param on_done fun(message_by_key: table<string, string>)
local function run(jobs, on_done)
  ---@type table<string, string>
  local message_by_key = {}
  local waiting_count = #jobs
  for _, job in ipairs(jobs) do
    local command = build_command(job)
    conversion_queue.add {
      is_wanted = function() return true end,
      on_dropped = function() end,
      run = function(on_converted)
        conversion_process.run(command, function(result)
          if result.code ~= 0 then
            message_by_key[job.key] =
              conversion_warning.describe(command, result)
          end
          on_converted()
          waiting_count = waiting_count - 1
          if waiting_count == 0 then on_done(message_by_key) end
        end)
      end,
    }
  end
end

---@type PictureGeneratorProps
local INLAY_PICTURE_GENERATOR = {
  name = GENERATOR_NAME,
  version = GENERATOR_VERSION,
  settle_ms = SETTLE_MS,
  run = run,
}

return INLAY_PICTURE_GENERATOR
