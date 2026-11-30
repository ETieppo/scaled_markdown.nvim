local compact_font_integer_operand =
  require 'scaled_markdown.core.font.compact_font_integer_operand'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

local FIRST_OFFSET = 0

---@class IntegerOperandCaseProps
---@field bytes integer[]
---@field value integer?
---@field next_offset integer

---@type table<string, IntegerOperandCaseProps>
local CASES = {
  ['small zero'] = { bytes = { 139 }, value = 0, next_offset = 1 },
  ['small minimum'] = { bytes = { 32 }, value = -107, next_offset = 1 },
  ['small maximum'] = { bytes = { 246 }, value = 107, next_offset = 1 },
  ['positive minimum'] = { bytes = { 247, 0 }, value = 108, next_offset = 2 },
  ['positive maximum'] = { bytes = { 250, 255 }, value = 1131, next_offset = 2 },
  ['negative minimum'] = { bytes = { 251, 0 }, value = -108, next_offset = 2 },
  ['negative maximum'] = {
    bytes = { 254, 255 },
    value = -1131,
    next_offset = 2,
  },
  ['short integer prefix'] = { bytes = { 28, 0, 1 }, next_offset = 0 },
  ['fixed number prefix'] = { bytes = { 255, 0, 1, 0, 0 }, next_offset = 0 },
}

spec.describe('compact_font_integer_operand', function()
  for name, case in pairs(CASES) do
    spec.it('decodes ' .. name, function()
      local data = string.char(unpack(case.bytes))
      local value, next_offset =
        compact_font_integer_operand.read(data, FIRST_OFFSET, case.bytes[1])
      expect.equal(value, case.value, 'value')
      expect.equal(next_offset, case.next_offset, 'next offset')
    end)
  end
end)
