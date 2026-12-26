local animation_player = require 'scaled_markdown.core.image.animation_player'
local expect = require 'harness.assertions'
local frame_pacer = require 'scaled_markdown.core.terminal.frame_pacer'
local frame_window = require 'scaled_markdown.core.image.frame_window'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local plugin_session = require 'helpers.plugin_session'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local screen_image_geometry =
  require 'scaled_markdown.core.render.screen_image_geometry'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local FRAME_DELAY_MS = 40
local SLOW_FRAME_DELAY_MS = 10000
local ICON_HOLD_MS = 300
local WAIT_MS = 1000
---@type table<integer, integer>
local TICK_MS_BY_FRAME_RATE = { [12] = 20, [30] = 8, [60] = 5, [144] = 5 }

---@param frames string[]
---@param delay_ms? integer
---@return FrameChunkProps
local function chunk_of(frames, delay_ms)
  ---@type integer[]
  local delays_ms = {}
  for index = 1, #frames do
    delays_ms[index] = delay_ms or FRAME_DELAY_MS
  end
  return { frames = frames, delays_ms = delays_ms }
end

---@param is_looping boolean
---@param frames string[]
---@param delay_ms? integer
---@param path? string
---@return integer
local function register_frames(is_looping, frames, delay_ms, path)
  local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
  local window = frame_window.new(is_looping)
  window.put(1, chunk_of(frames, delay_ms))
  window.finish(1)
  animation_player.register(image_id, { window = window, path = path })
  return image_id
end

---@return integer
local function register_animation()
  return register_frames(true, { 'one', 'two', 'three' })
end

---@param is_looping boolean
---@param on_chunk? fun()
---@return integer
---@return FrameWindowProps
local function register_first_chunk(is_looping, on_chunk)
  local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
  local window = frame_window.new(is_looping)
  window.put(1, chunk_of { 'one', 'two' })
  animation_player.register(image_id, { window = window, on_chunk = on_chunk })
  return image_id, window
end

---@type ScreenImagePlacementProps[]
local visible_placements = {}

---@param placements ScreenImagePlacementProps[]
local function paint(placements)
  visible_placements = placements
  animation_player.on_painted(placements)
end

---@return string[]
local function capture_sent()
  ---@type string[]
  local sent = {}
  stub.replace(
    vim.api,
    'nvim_ui_send',
    ---@param output string
    function(output) sent[#sent + 1] = output end
  )
  return sent
end

spec.describe('animation_player', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    stub.replace(positioned_image_painter, 'request_repaint', function() end)
    visible_placements = {}
    stub.replace(
      screen_image_geometry,
      'collect',
      function() return visible_placements end
    )
  end)
  spec.after_each(function() animation_player.reset() end)

  spec.it('shows the first frame in place of the still picture', function()
    local image_id = register_animation()
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'one',
      'first frame'
    )
  end)

  spec.it('sends the next frames where the picture was painted', function()
    local sent = capture_sent()
    local image_id = register_animation()
    paint {
      { screen_row = 3, screen_col = 5, image_id = image_id },
    }
    vim.wait(WAIT_MS, function() return #sent >= 2 end)
    expect.at_least(#sent, 2, 'frames sent')
    expect.matches(sent[1], '\27%[3;5Htwo', 'second frame at its place')
  end)

  spec.it('keeps the frame rate when ticks miss the due time', function()
    local sent = capture_sent()
    local clock = 0
    stub.replace(vim.uv, 'now', function()
      clock = clock + 30
      return clock
    end)
    local image_id = register_frames(true, { 'one', 'two' }, 50)
    local start = clock
    paint {
      { screen_row = 3, screen_col = 5, image_id = image_id },
    }
    vim.wait(WAIT_MS, function() return clock - start >= 600 end)
    animation_player.reset()
    expect.equal(#sent, 12, 'one frame per 50 ms over 600 ms')
  end)

  spec.it('pauses a picture that is not painted whole', function()
    local sent = capture_sent()
    local image_id = register_animation()
    paint {
      { screen_row = 3, screen_col = 5, image_id = image_id, strip = 1 },
    }
    vim.wait(FRAME_DELAY_MS * 3, function() return #sent > 0 end)
    expect.equal(#sent, 0, 'nothing sent')
  end)

  spec.it('sends each frame to every copy of a picture', function()
    local sent = capture_sent()
    local image_id = register_animation()
    paint {
      { screen_row = 3, screen_col = 5, image_id = image_id },
      { screen_row = 3, screen_col = 50, image_id = image_id },
    }
    vim.wait(WAIT_MS, function() return #sent >= 1 end)
    expect.matches(sent[1] or '', '\27%[3;5Htwo', 'first copy')
    expect.matches(sent[1] or '', '\27%[3;50Htwo', 'second copy')
  end)

  spec.it('stops sending once the picture is no longer on screen', function()
    local sent = capture_sent()
    local image_id = register_animation()
    paint { { screen_row = 3, screen_col = 5, image_id = image_id } }
    visible_placements = {}
    vim.wait(FRAME_DELAY_MS * 3, function() return #sent > 0 end)
    expect.equal(#sent, 0, 'nothing sent')
  end)

  spec.it('keeps its frame while covered before the next paint', function()
    local image_id = register_animation()
    paint { { screen_row = 3, screen_col = 5, image_id = image_id } }
    visible_placements = {}
    vim.wait(FRAME_DELAY_MS * 4, function() return false end)
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'one',
      'frame kept'
    )
    local sent = capture_sent()
    visible_placements =
      { { screen_row = 3, screen_col = 5, image_id = image_id } }
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    expect.matches(sent[1] or '', 'two', 'resumes at the next frame')
  end)

  spec.it('pauses while the popup menu is open', function()
    local sent = capture_sent()
    stub.replace(vim.fn, 'pumvisible', function() return 1 end)
    local image_id = register_animation()
    paint { { screen_row = 3, screen_col = 5, image_id = image_id } }
    vim.wait(FRAME_DELAY_MS * 3, function() return #sent > 0 end)
    expect.equal(#sent, 0, 'nothing sent')
  end)

  spec.it('skips frames while the terminal is busy', function()
    local sent = capture_sent()
    local is_busy = true
    stub.replace(frame_pacer, 'is_waiting', function() return is_busy end)
    local image_id, window = register_first_chunk(true)
    window.put(2, chunk_of { 'three', 'four' })
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    vim.wait(
      WAIT_MS,
      function() return animation_player.chunk_index(image_id) == 2 end
    )
    expect.equal(#sent, 0, 'nothing sent')
    is_busy = false
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    expect.falsy((sent[1] or ''):find 'two', 'not the frame it missed')
  end)

  spec.it('sends a frame it held back once the terminal is free', function()
    local sent = capture_sent()
    local is_busy = true
    stub.replace(frame_pacer, 'is_waiting', function() return is_busy end)
    local image_id = register_frames(true, { 'one', 'two' }, FRAME_DELAY_MS)
    local placement = { screen_row = 1, screen_col = 1, image_id = image_id }
    local clock = vim.uv.now() + FRAME_DELAY_MS
    stub.replace(vim.uv, 'now', function() return clock end)
    paint { placement }
    vim.wait(FRAME_DELAY_MS * 3, function() return #sent > 0 end)
    expect.equal(#sent, 0, 'held back')
    is_busy = false
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    expect.matches(sent[1] or '', 'two', 'sent before the next one is due')
  end)

  spec.it('checks for due frames as often as the frame rate needs', function()
    ---@type integer?
    local interval_ms = nil
    stub.replace(vim.uv, 'new_timer', function()
      return {
        start = function(_, _, repeat_ms) interval_ms = repeat_ms end,
        stop = function() end,
        close = function() end,
      }
    end)
    for frame_rate, expected_ms in pairs(TICK_MS_BY_FRAME_RATE) do
      plugin_session.start {
        renderer = 'plain',
        videos = { frame_rate = frame_rate },
      }
      animation_player.reset()
      paint {
        { screen_row = 1, screen_col = 1, image_id = register_animation() },
      }
      expect.equal(interval_ms, expected_ms, 'at ' .. frame_rate)
    end
  end)

  spec.it('stops on the last frame without loop', function()
    local sent = capture_sent()
    local image_id = register_frames(false, { 'one', 'two' })
    paint {
      { screen_row = 1, screen_col = 1, image_id = image_id },
    }
    vim.wait(FRAME_DELAY_MS * 6, function() return false end)
    expect.equal(#sent, 1, 'one step')
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'two',
      'last frame'
    )
  end)

  spec.it('waits on the last converted frame until more arrive', function()
    local sent = capture_sent()
    local image_id, window = register_first_chunk(true)
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    vim.wait(FRAME_DELAY_MS * 6, function() return false end)
    expect.equal(#sent, 1, 'one step, then waiting')
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'two',
      'held on the last converted frame'
    )
    expect.truthy(animation_player.late_ms(image_id) > 0, 'late')
    window.put(2, chunk_of { 'three' })
    expect.equal(animation_player.late_ms(image_id), 0, 'no longer late')
    vim.wait(WAIT_MS, function() return #sent > 1 end)
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'three',
      'plays on once frames arrive'
    )
  end)

  spec.it('asks for more when it reaches the next chunk', function()
    local request_count = 0
    local image_id, window = register_first_chunk(
      true,
      function() request_count = request_count + 1 end
    )
    window.put(2, chunk_of { 'three', 'four' })
    local sent = capture_sent()
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    vim.wait(WAIT_MS, function() return #sent >= 1 end)
    expect.equal(request_count, 0, 'still in the first chunk')
    vim.wait(WAIT_MS, function() return #sent >= 2 end)
    expect.equal(request_count, 1, 'reached the second')
    expect.equal(animation_player.chunk_index(image_id), 2, 'chunk')
  end)

  spec.it('asks for nothing while paused or off screen', function()
    local request_count = 0
    local image_id, window = register_first_chunk(
      true,
      function() request_count = request_count + 1 end
    )
    window.put(2, chunk_of { 'three' })
    capture_sent()
    vim.wait(FRAME_DELAY_MS * 4, function() return false end)
    expect.equal(request_count, 0, 'off screen')
    animation_player.toggle(image_id)
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    vim.wait(FRAME_DELAY_MS * 4, function() return false end)
    expect.equal(request_count, 0, 'paused')
    expect.equal(animation_player.late_ms(image_id), 0, 'not late')
  end)

  spec.it('asks for the start of a long video to play it again', function()
    local request_count = 0
    local image_id, window = register_first_chunk(
      false,
      function() request_count = request_count + 1 end
    )
    window.put(2, chunk_of { 'three' })
    window.finish(2)
    local sent = capture_sent()
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    vim.wait(WAIT_MS, function() return #sent >= 2 end)
    request_count = 0
    window.evict(2)
    animation_player.toggle(image_id)
    expect.equal(request_count, 1, 'asked')
    expect.equal(animation_player.chunk_index(image_id), 1, 'at its start')
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'three',
      'keeps its frame meanwhile'
    )
  end)

  spec.it('goes back to the still picture when stopped', function()
    local image_id = register_animation()
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    local sent = capture_sent()
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    animation_player.stop(image_id)
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'poster',
      'still picture'
    )
    expect.falsy(animation_player.is_animated(image_id), 'no longer playing')
  end)

  spec.it('holds its frame while paused and goes on from it', function()
    local sent = capture_sent()
    local image_id = register_animation()
    local placement = { screen_row = 1, screen_col = 1, image_id = image_id }
    expect.truthy(animation_player.toggle(image_id), 'paused')
    paint { placement }
    vim.wait(FRAME_DELAY_MS * 4, function() return #sent > 0 end)
    expect.equal(#sent, 0, 'nothing sent')
    animation_player.toggle(image_id)
    paint { placement }
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    expect.matches(sent[1] or '', 'two', 'next frame')
  end)

  spec.it('starts over when played after its end', function()
    local image_id = register_frames(false, { 'one', 'two' })
    local placement = { screen_row = 1, screen_col = 1, image_id = image_id }
    local sent = capture_sent()
    paint { placement }
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    animation_player.toggle(image_id)
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'one',
      'first frame'
    )
  end)

  spec.it('sends the pause icon once while it does not fade', function()
    local sent = capture_sent()
    local image_id =
      register_frames(true, { 'one', 'two' }, SLOW_FRAME_DELAY_MS)
    paint {
      { screen_row = 3, screen_col = 5, image_id = image_id },
    }
    animation_player.flash(image_id)
    vim.wait(ICON_HOLD_MS, function() return #sent > 1 end)
    expect.equal(#sent, 1, 'sent')
  end)

  spec.it('loads the frames of a waiting video when first played', function()
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    local load_count = 0
    animation_player.prepare(
      image_id,
      '/clip.mp4',
      function() load_count = load_count + 1 end
    )
    expect.truthy(animation_player.is_animated(image_id), 'playable')
    expect.equal(load_count, 0, 'not loaded yet')
    animation_player.toggle(image_id)
    animation_player.toggle(image_id)
    animation_player.toggle(image_id)
    expect.equal(load_count, 1, 'loaded once')
  end)

  spec.it('remembers a pause when the picture is converted again', function()
    local path = '/clip.mp4'
    local image_id = register_frames(true, { 'one', 'two' }, nil, path)
    expect.equal(animation_player.was_paused(path), nil, 'no choice yet')
    animation_player.toggle(image_id)
    expect.equal(animation_player.was_paused(path), true, 'paused')
    animation_player.toggle(image_id)
    expect.equal(animation_player.was_paused(path), false, 'played')
  end)
end)
