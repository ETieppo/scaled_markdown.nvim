local expect = require 'harness.assertions'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local spec = require 'harness.spec'

local IMAGE_ID = 4242

---@param width integer
---@param height integer
---@return string
local function build_frame(width, height)
  return kitty_frame.build(IMAGE_ID, 'png', width, height)
end

spec.describe('playback_icon on a kitty frame', function()
  spec.it('blends the icon over the middle of the frame', function()
    local frame = build_frame(200, 100)
    local drawn = playback_icon.draw(frame, playback_icon.PLAY, 1)
    expect.equal(drawn:sub(1, #frame), frame, 'frame first')
    expect.matches(
      drawn:sub(#frame + 1),
      '^\27_Ga=f,i=4242,r=1,f=32,s=30,v=30,x=85,y=35,',
      'icon'
    )
  end)

  spec.it('leaves a small frame and a playing one alone', function()
    local small, large = build_frame(20, 20), build_frame(200, 100)
    expect.equal(
      playback_icon.draw(small, playback_icon.PLAY, 1),
      small,
      'too small'
    )
    expect.equal(playback_icon.draw(large, nil, 1), large, 'no icon')
  end)
end)
