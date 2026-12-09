local expect = require 'harness.assertions'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local spec = require 'harness.spec'

local BUF = 1
local PATH = '/diagram.png'
local OWN = 200
local ROOM = 90

---@param starts_fitted boolean
---@param own_columns? integer
---@param room_columns? integer
---@return integer
local function resolve(starts_fitted, own_columns, room_columns)
  return picture_zoom.resolve(
    BUF,
    PATH,
    own_columns or OWN,
    room_columns or ROOM,
    starts_fitted
  )
end

spec.describe('picture_zoom', function()
  ---@type integer
  local change_count

  spec.before_each(function()
    picture_zoom.release(BUF)
    change_count = 0
    picture_zoom.set_changed_listener(
      function() change_count = change_count + 1 end
    )
  end)

  spec.it('starts a picture at its own size', function()
    expect.equal(resolve(false), OWN, 'columns')
    expect.truthy(picture_zoom.can_zoom(BUF, PATH), 'wider than its room')
  end)

  spec.it(
    'starts a picture that asks for it fitted to its room',
    function() expect.equal(resolve(true), ROOM, 'columns') end
  )

  spec.it(
    'starts fitted down to two fifths of its size',
    function() expect.equal(resolve(true, 225), ROOM, 'columns') end
  )

  spec.it(
    'keeps its own size where fitting would make it unreadable',
    function()
      expect.equal(resolve(true, 300), 300, 'columns')
      expect.truthy(picture_zoom.step(BUF, PATH, -1), 'smaller when asked')
      expect.equal(resolve(true, 300), 240, 'a step smaller')
    end
  )

  spec.it('does not zoom a picture that fits', function()
    expect.equal(resolve(true, 60), 60, 'own size')
    expect.falsy(picture_zoom.can_zoom(BUF, PATH), 'fits')
    expect.falsy(picture_zoom.step(BUF, PATH, -1), 'smaller')
    expect.falsy(picture_zoom.can_zoom(BUF, '/unknown.png'), 'never drawn')
    expect.falsy(picture_zoom.step(BUF, '/unknown.png', 1), 'never drawn')
  end)

  spec.it('grows by a quarter a step up to its own size', function()
    resolve(true)
    ---@type integer[]
    local columns = {}
    while picture_zoom.step(BUF, PATH, 1) do
      columns[#columns + 1] = resolve(true)
    end
    expect.deep_equal(columns, { 113, 141, 176, OWN }, 'columns')
    expect.equal(change_count, 4, 'changes reported')
  end)

  spec.it('shrinks by a step down to its room', function()
    resolve(false)
    ---@type integer[]
    local columns = {}
    while picture_zoom.step(BUF, PATH, -1) do
      columns[#columns + 1] = resolve(false)
    end
    expect.deep_equal(columns, { 160, 128, 102, ROOM }, 'columns')
  end)

  spec.it('takes several steps at once', function()
    resolve(true)
    picture_zoom.step(BUF, PATH, 9)
    expect.equal(resolve(true), OWN, 'own size')
    picture_zoom.step(BUF, PATH, -2)
    expect.equal(resolve(true), 128, 'two steps back')
  end)

  spec.it('says what a step would show without taking it', function()
    resolve(true)
    expect.equal(picture_zoom.columns_after(BUF, PATH, 1), 113, 'larger')
    expect.equal(picture_zoom.columns_after(BUF, PATH, -1), ROOM, 'smaller')
    expect.equal(resolve(true), ROOM, 'unchanged')
    expect.is_nil(picture_zoom.columns_after(BUF, '/unknown.png', 1), 'unknown')
  end)

  spec.it('follows the room until the picture is zoomed', function()
    resolve(true)
    expect.equal(resolve(true, OWN, 120), 120, 'wider room')
    picture_zoom.step(BUF, PATH, 1)
    local zoomed = resolve(true, OWN, 120)
    expect.equal(resolve(true, OWN, 130), zoomed, 'kept after a zoom')
    expect.equal(resolve(true, OWN, 180), 180, 'never narrower than its room')
  end)

  spec.it('remembers the size last shown', function()
    resolve(true)
    expect.is_nil(picture_zoom.shown_columns(BUF, PATH), 'nothing shown yet')
    picture_zoom.mark_shown(BUF, PATH, ROOM)
    expect.equal(picture_zoom.shown_columns(BUF, PATH), ROOM, 'shown')
  end)

  spec.it('forgets a buffer', function()
    resolve(true)
    picture_zoom.step(BUF, PATH, 1)
    picture_zoom.release(BUF)
    expect.falsy(picture_zoom.can_zoom(BUF, PATH), 'forgotten')
    expect.equal(resolve(true), ROOM, 'starts again')
  end)
end)
