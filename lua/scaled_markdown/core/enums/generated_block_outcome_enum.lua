---@alias GeneratedBlockOutcomeEnum 'drawn'|'edited'|'failed'|'pending'|'unavailable'

---@class GeneratedBlockOutcomeEnumProps
---@field DRAWN GeneratedBlockOutcomeEnum
---@field EDITED GeneratedBlockOutcomeEnum
---@field FAILED GeneratedBlockOutcomeEnum
---@field PENDING GeneratedBlockOutcomeEnum
---@field UNAVAILABLE GeneratedBlockOutcomeEnum

---@type GeneratedBlockOutcomeEnumProps
local GENERATED_BLOCK_OUTCOME_ENUM = {
  DRAWN = 'drawn',
  EDITED = 'edited',
  FAILED = 'failed',
  PENDING = 'pending',
  UNAVAILABLE = 'unavailable',
}

return GENERATED_BLOCK_OUTCOME_ENUM
