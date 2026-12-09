local expect = require 'harness.assertions'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local spec = require 'harness.spec'

local BUF = 1
local PATH = '/formula.png'
local STEP = picture_pan.STEP_COLUMNS

spec.describe('picture_pan', function()
  ---@type integer
  local change_count

  spec.before_each(function()
    picture_pan.release(BUF)
    change_count = 0
    picture_pan.set_changed_listener(
      function() change_count = change_count + 1 end
    )
  end)

  spec.it('starts every picture at its left edge', function()
    expect.equal(picture_pan.resolve(BUF, PATH, 30), 0, 'offset')
    expect.truthy(picture_pan.can_pan(BUF, PATH), 'wider than its room')
  end)

  spec.it('does not pan a picture that fits', function()
    picture_pan.resolve(BUF, PATH, -5)
    expect.falsy(picture_pan.can_pan(BUF, PATH), 'fits')
    expect.falsy(picture_pan.step(BUF, PATH, 1), 'moved')
    expect.falsy(picture_pan.can_pan(BUF, '/unknown.png'), 'never drawn')
    expect.falsy(picture_pan.step(BUF, '/unknown.png', 1), 'never drawn')
  end)

  spec.it('moves by steps and stops at both edges', function()
    picture_pan.resolve(BUF, PATH, STEP * 2 + 3)
    expect.truthy(picture_pan.step(BUF, PATH, 1), 'first step')
    expect.equal(picture_pan.resolve(BUF, PATH, STEP * 2 + 3), STEP, 'offset')
    expect.truthy(picture_pan.step(BUF, PATH, 5), 'past the right edge')
    expect.equal(
      picture_pan.resolve(BUF, PATH, STEP * 2 + 3),
      STEP * 2 + 3,
      'right edge'
    )
    expect.falsy(picture_pan.step(BUF, PATH, 1), 'already at the edge')
    expect.truthy(picture_pan.step(BUF, PATH, -9), 'past the left edge')
    expect.equal(picture_pan.resolve(BUF, PATH, STEP * 2 + 3), 0, 'left edge')
    expect.equal(change_count, 3, 'changes reported')
  end)

  spec.it('pulls the offset back when the room grows', function()
    picture_pan.resolve(BUF, PATH, 40)
    picture_pan.step(BUF, PATH, 5)
    expect.equal(picture_pan.resolve(BUF, PATH, 10), 10, 'narrower overflow')
    expect.equal(picture_pan.resolve(BUF, PATH, 0), 0, 'fits now')
  end)

  spec.it('lists the offsets one and two steps away, nearest first', function()
    picture_pan.resolve(BUF, PATH, STEP * 10)
    picture_pan.step(BUF, PATH, 4)
    expect.deep_equal(
      picture_pan.list_nearby(BUF, PATH),
      { STEP * 5, STEP * 3, STEP * 6, STEP * 2 },
      'in the middle'
    )
  end)

  spec.it('lists no offset past an edge, and none twice', function()
    picture_pan.resolve(BUF, PATH, STEP + 3)
    expect.deep_equal(
      picture_pan.list_nearby(BUF, PATH),
      { STEP, STEP + 3 },
      'at the left edge'
    )
    picture_pan.step(BUF, PATH, 2)
    expect.deep_equal(
      picture_pan.list_nearby(BUF, PATH),
      { STEP + 3 - STEP, 0 },
      'at the right edge'
    )
    expect.deep_equal(
      picture_pan.list_nearby(BUF, '/unknown.png'),
      {},
      'never drawn'
    )
  end)

  spec.it('keeps the middle of the view when the picture is resized', function()
    picture_pan.resolve(BUF, PATH, 110)
    picture_pan.step(BUF, PATH, 5)
    expect.equal(picture_pan.rescale(BUF, PATH, 0.5, 90, 10), 0, 'half size')
    expect.equal(picture_pan.rescale(BUF, PATH, 2, 90, 310), 125, 'twice')
    expect.equal(picture_pan.rescale(BUF, PATH, 2, 90, 100), 100, 'right edge')
    expect.equal(picture_pan.resolve(BUF, PATH, 110), 40, 'offset untouched')
    picture_pan.set(BUF, PATH, 125)
    expect.equal(picture_pan.resolve(BUF, PATH, 310), 125, 'offset set')
  end)

  spec.it(
    'zooms a picture never moved in on its middle',
    function()
      expect.equal(picture_pan.rescale(BUF, PATH, 2, 90, 90), 45, 'centered')
    end
  )

  spec.it('forgets a buffer', function()
    picture_pan.resolve(BUF, PATH, 40)
    picture_pan.release(BUF)
    expect.falsy(picture_pan.can_pan(BUF, PATH), 'forgotten')
  end)
end)
