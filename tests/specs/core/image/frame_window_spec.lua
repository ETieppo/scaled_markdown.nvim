local expect = require 'harness.assertions'
local frame_window = require 'scaled_markdown.core.image.frame_window'
local spec = require 'harness.spec'

---@param is_looping boolean
---@param chunk_count integer
---@return FrameWindowProps
local function window_of(is_looping, chunk_count)
  local window = frame_window.new(is_looping)
  for index = 1, chunk_count do
    window.put(index, { frames = { 'a', 'b' }, delays_ms = { 10, 20 } })
  end
  return window
end

---@param window FrameWindowProps
---@param chunk_count integer
---@return integer[]
local function list_held(window, chunk_count)
  ---@type integer[]
  local held = {}
  for index = 1, chunk_count do
    if window.has(index) then held[#held + 1] = index end
  end
  return held
end

spec.describe('frame_window', function()
  spec.it('goes from frame to frame and chunk to chunk', function()
    local window = window_of(false, 2)
    local second = window.find_next { chunk = 1, frame = 1 }
    expect.deep_equal(second, { chunk = 1, frame = 2 }, 'next frame')
    local third = window.find_next { chunk = 1, frame = 2 }
    expect.deep_equal(third, { chunk = 2, frame = 1 }, 'next chunk')
    expect.deep_equal(
      { window.read { chunk = 1, frame = 2 } },
      { 'b', 20 },
      'frame and delay'
    )
  end)

  spec.it('waits for a chunk it does not hold', function()
    local window = window_of(true, 1)
    expect.is_nil(window.find_next { chunk = 1, frame = 2 }, 'not there yet')
    expect.falsy(window.is_end { chunk = 1, frame = 2 }, 'not the end')
  end)

  spec.it('ends or loops after the last chunk', function()
    local last = { chunk = 2, frame = 2 }
    local once = window_of(false, 2)
    once.finish(2)
    expect.is_nil(once.find_next(last), 'no next frame')
    expect.truthy(once.is_end(last), 'end')
    local looping = window_of(true, 2)
    looping.finish(2)
    expect.deep_equal(
      looping.find_next(last),
      { chunk = 1, frame = 1 },
      'starts over'
    )
    expect.falsy(looping.is_end(last), 'no end')
  end)

  spec.it('reads ahead across the end of a loop', function()
    local looping = window_of(true, 0)
    expect.deep_equal(looping.list_upcoming(4), { 4, 5, 6 }, 'end unknown')
    looping.finish(5)
    expect.deep_equal(looping.list_upcoming(4), { 4, 5, 1 }, 'looping')
    local once = window_of(false, 0)
    once.finish(5)
    expect.deep_equal(once.list_upcoming(4), { 4, 5 }, 'playing once')
    local short = window_of(true, 0)
    short.finish(2)
    expect.deep_equal(short.list_upcoming(1), { 1, 2 }, 'each chunk once')
  end)

  spec.it('keeps the earliest end it is told', function()
    local window = window_of(true, 0)
    window.finish(2)
    window.finish(3)
    expect.deep_equal(window.list_upcoming(2), { 2, 1 }, 'ends at 2')
  end)

  spec.it('evicts the chunk that plays again last', function()
    local window = window_of(true, 6)
    window.finish(6)
    expect.equal(window.evict(4), 2, 'bytes freed')
    expect.deep_equal(list_held(window, 6), { 1, 2, 4, 5, 6 }, 'just played')
    expect.equal(window.byte_count(), 10, 'bytes held')
    window.evict(1)
    expect.deep_equal(list_held(window, 6), { 1, 2, 4, 5 }, 'played before 1')
  end)

  spec.it('evicts what has played before what is still to come', function()
    local window = window_of(true, 7)
    window.finish(7)
    window.evict(3)
    expect.deep_equal(list_held(window, 7), { 1, 3, 4, 5, 6, 7 }, 'played')
  end)

  spec.it('never evicts what plays next', function()
    local window = window_of(true, 3)
    expect.is_nil(window.evict(1), 'nothing to evict')
    expect.deep_equal(list_held(window, 3), { 1, 2, 3 }, 'all kept')
  end)
end)
