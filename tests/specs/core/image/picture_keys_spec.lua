local animation_player = require 'scaled_markdown.core.image.animation_player'
local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_fullscreen =
  require 'scaled_markdown.core.image.picture_fullscreen'
local picture_keys = require 'scaled_markdown.core.image.picture_keys'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local PICTURE_ROW = 1
local IMAGE_ID = 7
---@type PlacedPictureProps
local PICTURE =
  { source = { path = '/cat.png', reader = 'png', version = '1' } }
---@type PlacedPictureProps
local OTHER_PICTURE =
  { source = { path = '/dog.png', reader = 'png', version = '1' } }

---@type PlacedPictureProps
local VIDEO = {
  source = { path = '/clip.mp4', reader = 'mov', version = '1' },
  motion = { autoplay = false, loop = true },
}

---@param picture? PlacedPictureProps
---@return integer
local function open_picture(picture)
  local buf = buffer_factory.from_lines { 'a', '![cat](cat.png)', 'b' }
  image_placement_registry.add(
    buf,
    { row = PICTURE_ROW, col = 0, image_id = IMAGE_ID, picture = picture }
  )
  return buf
end

---@return PlacedPictureProps[]
local function record_opened()
  ---@type PlacedPictureProps[]
  local opened = {}
  stub.replace(
    picture_fullscreen,
    'open',
    function(picture) opened[#opened + 1] = picture end
  )
  return opened
end

---@param buf integer
---@param row integer
---@param col? integer
local function move_to(buf, row, col)
  vim.api.nvim_win_set_cursor(0, { row + 1, col or 0 })
  picture_keys.update(buf)
end

---@param key string
local function press(key) vim.api.nvim_feedkeys(vim.keycode(key), 'xt', false) end

---@param key string
---@return boolean
local function is_mapped(key)
  return vim.fn.maparg(key, 'n', false, true).buffer == 1
end

---@return boolean
local function is_play_mapped()
  return vim.fn.maparg('<CR>', 'n', false, true).desc
    == 'Play or pause the picture'
end

spec.describe('picture_keys', function()
  spec.before_each(function() plugin_session.start { renderer = 'plain' } end)

  spec.it('opens full screen on the line of a picture', function()
    local opened = record_opened()
    local buf = open_picture(PICTURE)
    move_to(buf, PICTURE_ROW)
    press 'f'
    expect.deep_equal(opened, { PICTURE }, 'opened')
    picture_keys.release(buf)
  end)

  spec.it('opens the picture under the cursor in a table row', function()
    local opened = record_opened()
    local buf =
      buffer_factory.from_lines { 'a', '| ![a](a.png) | ![b](b.png) |', 'b' }
    for start_col, picture in pairs { [2] = PICTURE, [16] = OTHER_PICTURE } do
      image_placement_registry.add(buf, {
        row = 0,
        col = 0,
        image_id = start_col,
        picture = picture,
        source = {
          row = PICTURE_ROW,
          start_col = start_col,
          end_col = start_col + 12,
        },
      })
    end
    for _, col in ipairs { 4, 18 } do
      move_to(buf, PICTURE_ROW, col)
      press 'f'
    end
    expect.deep_equal(opened, { PICTURE, OTHER_PICTURE }, 'opened')
    picture_keys.release(buf)
  end)

  spec.it('leaves the key alone on every other line', function()
    local buf = open_picture(PICTURE)
    move_to(buf, PICTURE_ROW)
    expect.truthy(is_mapped 'f', 'mapped on the picture')
    move_to(buf, 0)
    expect.falsy(is_mapped 'f', 'not mapped elsewhere')
  end)

  spec.it('leaves the key alone on a drawn heading', function()
    local buf = open_picture(nil)
    move_to(buf, PICTURE_ROW)
    expect.falsy(is_mapped 'f', 'not mapped')
  end)

  spec.it('gives back a mapping it replaced', function()
    local buf = open_picture(PICTURE)
    local called = false
    vim.keymap.set('n', 'f', function() called = true end, { buffer = buf })
    move_to(buf, PICTURE_ROW)
    move_to(buf, 0)
    press 'f'
    expect.truthy(called, 'own mapping works again')
  end)

  spec.it('maps the key that is set', function()
    plugin_session.start {
      renderer = 'plain',
      images = { keys = { fullscreen = 'gf' } },
    }
    local buf = open_picture(PICTURE)
    move_to(buf, PICTURE_ROW)
    expect.truthy(is_mapped 'gf', 'own key')
    expect.falsy(is_mapped 'f', 'default key')
    picture_keys.release(buf)
  end)

  spec.it('plays and pauses on the line of a video', function()
    stub.replace(animation_player, 'is_animated', function() return true end)
    local toggled = {}
    stub.replace(
      animation_player,
      'toggle',
      function(image_id) toggled[#toggled + 1] = image_id end
    )
    local buf = open_picture(VIDEO)
    move_to(buf, PICTURE_ROW)
    press '<CR>'
    expect.deep_equal(toggled, { IMAGE_ID }, 'toggled')
    picture_keys.release(buf)
  end)

  spec.it('leaves the play key alone on a still picture', function()
    stub.replace(animation_player, 'is_animated', function() return false end)
    local buf = open_picture(PICTURE)
    move_to(buf, PICTURE_ROW)
    expect.truthy(is_mapped 'f', 'full screen')
    expect.falsy(is_play_mapped(), 'play')
    picture_keys.release(buf)
  end)

  spec.it('maps the play key once the video can play', function()
    local is_ready = false
    stub.replace(
      animation_player,
      'is_animated',
      function() return is_ready end
    )
    local buf = open_picture(VIDEO)
    move_to(buf, PICTURE_ROW)
    expect.falsy(is_play_mapped(), 'before')
    is_ready = true
    picture_keys.update(buf)
    expect.truthy(is_play_mapped(), 'after')
    picture_keys.release(buf)
  end)

  spec.it('maps nothing when the key is off', function()
    plugin_session.start {
      renderer = 'plain',
      images = { keys = { fullscreen = false } },
    }
    local buf = open_picture(PICTURE)
    move_to(buf, PICTURE_ROW)
    expect.falsy(is_mapped 'f', 'turned off')
    picture_keys.release(buf)
  end)

  spec.it('flashes the icon on arriving, not on every redraw', function()
    ---@type integer[]
    local flashed = {}
    stub.replace(
      animation_player,
      'flash',
      function(image_id) flashed[#flashed + 1] = image_id end
    )
    local buf = open_picture(VIDEO)
    move_to(buf, PICTURE_ROW)
    expect.deep_equal(flashed, { IMAGE_ID }, 'on arriving')
    for _ = 1, 3 do
      picture_keys.update(buf)
    end
    expect.equal(#flashed, 1, 'not while the cursor stays')
    move_to(buf, PICTURE_ROW + 1)
    move_to(buf, PICTURE_ROW)
    expect.equal(#flashed, 2, 'on coming back')
    picture_keys.release(buf)
  end)

  spec.describe('on a picture that can be zoomed', function()
    local OWN_COLUMNS = 200
    local ROOM_COLUMNS = 90

    ---@return integer buf
    ---@return string path
    local function open_zoomable_picture()
      local buf = open_picture(PICTURE)
      local path = PICTURE.source.path
      picture_zoom.resolve(buf, path, OWN_COLUMNS, ROOM_COLUMNS, true)
      return buf, path
    end

    ---@param buf integer
    ---@param path string
    ---@return integer
    local function columns_of(buf, path)
      return picture_zoom.resolve(buf, path, OWN_COLUMNS, ROOM_COLUMNS, true)
    end

    spec.it('maps the zoom keys only there', function()
      plugin_session.start { renderer = 'plain', enabled = false }
      local buf = open_picture(PICTURE)
      picture_zoom.resolve(buf, PICTURE.source.path, 60, ROOM_COLUMNS, true)
      move_to(buf, PICTURE_ROW)
      expect.falsy(is_mapped '+', 'a picture that fits at its own size')
      picture_keys.release(buf)
      picture_zoom.release(buf)
      buf = open_zoomable_picture()
      move_to(buf, PICTURE_ROW)
      expect.truthy(is_mapped '+', 'larger')
      expect.truthy(is_mapped '-', 'smaller')
      move_to(buf, PICTURE_ROW + 1)
      expect.falsy(is_mapped '-', 'off the picture')
      picture_keys.release(buf)
      picture_zoom.release(buf)
    end)

    spec.it('zooms the picture, a count at a time', function()
      plugin_session.start { renderer = 'plain', enabled = false }
      local buf, path = open_zoomable_picture()
      move_to(buf, PICTURE_ROW)
      press '+'
      expect.equal(columns_of(buf, path), 113, 'one step larger')
      press '9+'
      expect.equal(columns_of(buf, path), OWN_COLUMNS, 'own size')
      press '-'
      expect.equal(columns_of(buf, path), 160, 'one step smaller')
      picture_keys.release(buf)
      picture_zoom.release(buf)
    end)

    spec.it('takes other keys and none', function()
      plugin_session.start {
        renderer = 'plain',
        enabled = false,
        images = { keys = { zoom_in = '<C-Up>', zoom_out = false } },
      }
      local buf = open_zoomable_picture()
      move_to(buf, PICTURE_ROW)
      expect.truthy(is_mapped '<C-Up>', 'larger')
      expect.falsy(is_mapped '+', 'default larger')
      expect.falsy(is_mapped '-', 'turned off')
      picture_keys.release(buf)
      picture_zoom.release(buf)
    end)
  end)

  spec.describe('on a picture wider than its room', function()
    ---@return integer
    local function open_wide_picture()
      local buf = open_picture(PICTURE)
      picture_pan.resolve(buf, PICTURE.source.path, 20)
      return buf
    end

    spec.it('maps the pan keys only there', function()
      plugin_session.start { renderer = 'plain', enabled = false }
      local buf = open_picture(PICTURE)
      picture_pan.resolve(buf, PICTURE.source.path, 0)
      move_to(buf, PICTURE_ROW)
      expect.falsy(is_mapped 'l', 'a picture that fits')
      picture_keys.release(buf)
      picture_pan.release(buf)
      buf = open_wide_picture()
      move_to(buf, PICTURE_ROW)
      expect.truthy(is_mapped 'h', 'left')
      expect.truthy(is_mapped 'l', 'right')
      move_to(buf, PICTURE_ROW + 1)
      expect.falsy(is_mapped 'l', 'off the picture')
      picture_keys.release(buf)
      picture_pan.release(buf)
    end)

    spec.it('moves the picture, a count at a time', function()
      plugin_session.start { renderer = 'plain', enabled = false }
      local buf = open_wide_picture()
      local path = PICTURE.source.path
      move_to(buf, PICTURE_ROW)
      press 'l'
      expect.equal(
        picture_pan.resolve(buf, path, 20),
        picture_pan.STEP_COLUMNS,
        'one step'
      )
      press '2l'
      expect.equal(picture_pan.resolve(buf, path, 20), 20, 'right edge')
      press '9h'
      expect.equal(picture_pan.resolve(buf, path, 20), 0, 'left edge')
      picture_keys.release(buf)
      picture_pan.release(buf)
    end)

    spec.it('takes other keys and none', function()
      plugin_session.start {
        renderer = 'plain',
        enabled = false,
        images = { keys = { pan_left = '<Left>', pan_right = false } },
      }
      local buf = open_wide_picture()
      move_to(buf, PICTURE_ROW)
      expect.truthy(is_mapped '<Left>', 'left')
      expect.falsy(is_mapped 'h', 'default left')
      expect.falsy(is_mapped 'l', 'turned off')
      picture_keys.release(buf)
      picture_pan.release(buf)
    end)
  end)
end)
