local expect = require 'harness.assertions'
local latex_health = require 'scaled_markdown.mods.latex.latex_health'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local MISSING_COMMAND = 'scaled-markdown-missing-ratex'

---@class HealthLineProps
---@field level string
---@field message string

---@param mod_config table<string, any>
---@return HealthLineProps[]
local function check(mod_config)
  ---@type HealthLineProps[]
  local lines = {}
  for _, level in ipairs { 'ok', 'info', 'warn' } do
    stub.replace(
      vim.health,
      level,
      ---@param message string
      function(message) lines[#lines + 1] = { level = level, message = message } end
    )
  end
  latex_health.check(mod_config --[[@as ModConfigProps]])
  return lines
end

spec.describe('latex_health', function()
  spec.it('says the RaTeX command was found', function()
    local lines = check { renderer = 'auto', command = vim.v.progpath }
    expect.equal(lines[1].level, 'ok', 'level')
    expect.matches(lines[1].message, "RaTeX command '.+' found", 'message')
  end)

  spec.it('notes a missing command when pictures are optional', function()
    local lines = check { renderer = 'auto', command = MISSING_COMMAND }
    expect.equal(lines[1].level, 'info', 'level')
    expect.matches(lines[1].message, 'not found', 'message')
  end)

  spec.it(
    'warns about a missing command when pictures are asked for',
    function()
      local lines = check { renderer = 'picture', command = MISSING_COMMAND }
      expect.equal(lines[1].level, 'warn', 'level')
      expect.matches(lines[1].message, 'not found', 'message')
    end
  )

  spec.it('says math stays text with the text renderer', function()
    local lines = check { renderer = 'text', command = MISSING_COMMAND }
    expect.equal(lines[1].level, 'info', 'level')
    expect.matches(lines[1].message, 'pictures off', 'message')
  end)
end)
