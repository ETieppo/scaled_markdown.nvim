local LEFT = 0
local CENTRE = 0.5
local RIGHT = 1
local UPPER = 0
local UPPER_MIDDLE = 1 / 3
local LOWER_MIDDLE = 2 / 3
local LOWER = 1

---@type number[]
local UPPER_LEFT_CORNER = { LEFT, UPPER }
---@type number[]
local UPPER_RIGHT_CORNER = { RIGHT, UPPER }
---@type number[]
local LOWER_LEFT_CORNER = { LEFT, LOWER }
---@type number[]
local LOWER_RIGHT_CORNER = { RIGHT, LOWER }

---@type number[]
local UPPER_LEFT = { LEFT, UPPER }
---@type number[]
local UPPER_CENTRE = { CENTRE, UPPER }
---@type number[]
local UPPER_RIGHT = { RIGHT, UPPER }
---@type number[]
local UPPER_MIDDLE_LEFT = { LEFT, UPPER_MIDDLE }
---@type number[]
local UPPER_MIDDLE_RIGHT = { RIGHT, UPPER_MIDDLE }
---@type number[]
local LOWER_MIDDLE_LEFT = { LEFT, LOWER_MIDDLE }
---@type number[]
local LOWER_MIDDLE_RIGHT = { RIGHT, LOWER_MIDDLE }
---@type number[]
local LOWER_LEFT = { LEFT, LOWER }
---@type number[]
local LOWER_CENTRE = { CENTRE, LOWER }
---@type number[]
local LOWER_RIGHT = { RIGHT, LOWER }

---@type WedgeShapeProps[]
local WEDGE_SHAPES = {
  {
    codepoint = 0x1FB3C,
    corner = LOWER_LEFT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = LOWER_CENTRE,
  },
  {
    codepoint = 0x1FB3D,
    corner = LOWER_LEFT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = LOWER_RIGHT,
  },
  {
    codepoint = 0x1FB3E,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = LOWER_CENTRE,
  },
  {
    codepoint = 0x1FB3F,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = LOWER_RIGHT,
  },
  {
    codepoint = 0x1FB40,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_LEFT,
    line_end = LOWER_CENTRE,
  },
  {
    codepoint = 0x1FB41,
    corner = LOWER_RIGHT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = UPPER_CENTRE,
  },
  {
    codepoint = 0x1FB42,
    corner = LOWER_RIGHT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = UPPER_RIGHT,
  },
  {
    codepoint = 0x1FB43,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = UPPER_CENTRE,
  },
  {
    codepoint = 0x1FB44,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = UPPER_RIGHT,
  },
  {
    codepoint = 0x1FB45,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_LEFT,
    line_end = UPPER_CENTRE,
  },
  {
    codepoint = 0x1FB46,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB47,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_CENTRE,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB48,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_LEFT,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB49,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_CENTRE,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB4A,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_LEFT,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB4B,
    corner = LOWER_RIGHT_CORNER,
    line_start = LOWER_CENTRE,
    line_end = UPPER_RIGHT,
  },
  {
    codepoint = 0x1FB4C,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_CENTRE,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB4D,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_LEFT,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB4E,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_CENTRE,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB4F,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_LEFT,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB50,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_CENTRE,
    line_end = LOWER_RIGHT,
  },
  {
    codepoint = 0x1FB51,
    corner = LOWER_LEFT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB52,
    corner = UPPER_RIGHT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = LOWER_CENTRE,
  },
  {
    codepoint = 0x1FB53,
    corner = UPPER_RIGHT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = LOWER_RIGHT,
  },
  {
    codepoint = 0x1FB54,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = LOWER_CENTRE,
  },
  {
    codepoint = 0x1FB55,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = LOWER_RIGHT,
  },
  {
    codepoint = 0x1FB56,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_LEFT,
    line_end = LOWER_CENTRE,
  },
  {
    codepoint = 0x1FB57,
    corner = UPPER_LEFT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = UPPER_CENTRE,
  },
  {
    codepoint = 0x1FB58,
    corner = UPPER_LEFT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = UPPER_RIGHT,
  },
  {
    codepoint = 0x1FB59,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = UPPER_CENTRE,
  },
  {
    codepoint = 0x1FB5A,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = UPPER_RIGHT,
  },
  {
    codepoint = 0x1FB5B,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_LEFT,
    line_end = UPPER_CENTRE,
  },
  {
    codepoint = 0x1FB5C,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_MIDDLE_LEFT,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB5D,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_CENTRE,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB5E,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_LEFT,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB5F,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_CENTRE,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB60,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_LEFT,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB61,
    corner = UPPER_LEFT_CORNER,
    line_start = LOWER_CENTRE,
    line_end = UPPER_RIGHT,
  },
  {
    codepoint = 0x1FB62,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_CENTRE,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB63,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_LEFT,
    line_end = UPPER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB64,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_CENTRE,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB65,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_LEFT,
    line_end = LOWER_MIDDLE_RIGHT,
  },
  {
    codepoint = 0x1FB66,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_CENTRE,
    line_end = LOWER_RIGHT,
  },
  {
    codepoint = 0x1FB67,
    corner = UPPER_RIGHT_CORNER,
    line_start = UPPER_MIDDLE_LEFT,
    line_end = LOWER_MIDDLE_RIGHT,
  },
}

return WEDGE_SHAPES
