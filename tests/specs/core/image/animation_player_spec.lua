local animation_player = require 'scaled_markdown.core.image.animation_player'
local expect = require 'harness.assertions'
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

---@return integer
local function register_animation()
  local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
  animation_player.register(
    image_id,
    { 'one', 'two', 'three' },
    { FRAME_DELAY_MS, FRAME_DELAY_MS, FRAME_DELAY_MS },
    true,
    true
  )
  return image_id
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
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    animation_player.register(
      image_id,
      { 'one', 'two' },
      { 50, 50 },
      true,
      true
    )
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

  spec.it('stops on the last frame without loop', function()
    local sent = capture_sent()
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    animation_player.register(
      image_id,
      { 'one', 'two' },
      { FRAME_DELAY_MS, FRAME_DELAY_MS },
      false,
      true
    )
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
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    animation_player.register(
      image_id,
      { 'one', 'two' },
      { FRAME_DELAY_MS, FRAME_DELAY_MS },
      true,
      false
    )
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    vim.wait(FRAME_DELAY_MS * 6, function() return false end)
    expect.equal(#sent, 1, 'one step, then waiting')
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'two',
      'held on the last converted frame'
    )
    animation_player.append(image_id, { 'three' }, { FRAME_DELAY_MS }, true)
    vim.wait(WAIT_MS, function() return #sent > 1 end)
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'three',
      'plays on once frames arrive'
    )
  end)

  spec.it('goes back to the first frame when stopped', function()
    local image_id = register_animation()
    paint { { screen_row = 1, screen_col = 1, image_id = image_id } }
    local sent = capture_sent()
    vim.wait(WAIT_MS, function() return #sent > 0 end)
    animation_player.stop(image_id)
    expect.equal(
      graphics_image_registry.positioned(image_id).payload,
      'one',
      'first frame'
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
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    animation_player.register(
      image_id,
      { 'one', 'two' },
      { FRAME_DELAY_MS, FRAME_DELAY_MS },
      false,
      true
    )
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
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    local delays = { SLOW_FRAME_DELAY_MS, SLOW_FRAME_DELAY_MS }
    animation_player.register(image_id, { 'one', 'two' }, delays, true, true)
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
    local image_id = graphics_image_registry.register_positioned('poster', 4, 2)
    local frames, delays = { 'one', 'two' }, { FRAME_DELAY_MS, FRAME_DELAY_MS }
    animation_player.register(image_id, frames, delays, true, true, path)
    expect.equal(animation_player.was_paused(path), nil, 'no choice yet')
    animation_player.toggle(image_id)
    expect.equal(animation_player.was_paused(path), true, 'paused')
    animation_player.toggle(image_id)
    expect.equal(animation_player.was_paused(path), false, 'played')
  end)
end)
