local expect = require 'harness.assertions'
local iterm_image = require 'scaled_markdown.core.terminal.iterm_image'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local spec = require 'harness.spec'

local WIDTH = 120
local HEIGHT = 60
local BAND_COUNT = 10

---@param width integer
---@param height integer
---@param band_count integer
---@return string
local function build_payload(width, height, band_count)
  return ('\27P0;1;0q"1;1;%d;%d#0;2;0;0;0'):format(width, height)
    .. ('#0!120~-'):rep(band_count)
    .. '\27\\'
end

---@param payload string
---@return string
local function without_icon(payload)
  return (
    payload:gsub('#254;2;6;7;9#255;2;100;100;100', ''):gsub('%$#254[^-]*', '')
  )
end

---@param payload string
---@return integer[]
local function bands_with_icon(payload)
  ---@type integer[]
  local bands = {}
  local band = 0
  for content in payload:gmatch '([^-]*)-' do
    if content:find('$#255', 1, true) then bands[#bands + 1] = band end
    band = band + 1
  end
  return bands
end

---@param payload string
---@param band integer
---@return integer
local function lowest_icon_row(payload, band)
  local lowest = 0
  local contents = vim.split(payload, '-', { plain = true })
  local icon = contents[band + 1]:match '%$#254(.*)' or ''
  for sixel in icon:gmatch '[?-~]' do
    local bits = sixel:byte() - ('?'):byte()
    lowest = math.max(lowest, select(2, math.frexp(bits)))
  end
  return lowest
end

spec.describe('playback_icon', function()
  spec.it('leaves the frame alone without an icon', function()
    local payload = build_payload(WIDTH, HEIGHT, BAND_COUNT)
    expect.equal(playback_icon.draw(payload, nil, 1), payload, 'unchanged')
  end)

  spec.it('leaves a picture too small for an icon alone', function()
    local payload = build_payload(WIDTH, 12, 2)
    expect.equal(
      playback_icon.draw(payload, playback_icon.PLAY, 1),
      payload,
      'unchanged'
    )
  end)

  spec.it('draws over the middle of the frame', function()
    local payload = build_payload(WIDTH, HEIGHT, BAND_COUNT)
    local drawn = playback_icon.draw(payload, playback_icon.PLAY, 1)
    expect.equal(without_icon(drawn), payload, 'frame kept')
    expect.deep_equal(bands_with_icon(drawn), { 3, 4, 5, 6 }, 'bands')
    expect.matches(drawn, '%$#255!48%?', 'centered across')
  end)

  spec.it('goes back to the color of the frame after each band', function()
    local payload = ('\27P0;1;0q"1;1;%d;%d#7;2;90;0;0#7'):format(WIDTH, HEIGHT)
      .. ('!120~-'):rep(BAND_COUNT)
      .. '\27\\'
    local drawn = playback_icon.draw(payload, playback_icon.PLAY, 1)
    local count = 0
    for band in drawn:gmatch '[^-]*%$#255[^-]*-' do
      count = count + 1
      expect.matches(band, '#7%-$', 'color restored')
    end
    expect.equal(count, 4, 'bands')
  end)

  spec.it('fades out', function()
    local payload = build_payload(WIDTH, HEIGHT, BAND_COUNT)
    local full = playback_icon.draw(payload, playback_icon.PAUSE, 1)
    local faded = playback_icon.draw(payload, playback_icon.PAUSE, 0.3)
    expect.truthy(full ~= faded, 'changes with the opacity')
  end)

  spec.it('lays the icon over a jpeg frame', function()
    local payload = iterm_image.build('jpeg', WIDTH, HEIGHT)
    expect.equal(playback_icon.draw(payload, nil, 1), payload, 'no icon')
    local drawn = playback_icon.draw(payload, playback_icon.PLAY, 1)
    expect.equal(drawn:sub(1, #payload), payload, 'frame kept')
    expect.matches(drawn:sub(#payload + 1), '\27_Ga=T', 'icon after it')
    local tiny = iterm_image.build('jpeg', WIDTH, 12)
    expect.equal(
      playback_icon.draw(tiny, playback_icon.PLAY, 1),
      tiny,
      'too small'
    )
  end)

  spec.it('places the icon on strips by the size of a jpeg frame', function()
    local strip = build_payload(WIDTH, 30, 5)
    local strips = { strip, strip }
    expect.deep_equal(
      playback_icon.draw_strips(
        strips,
        iterm_image.build('jpeg', WIDTH, HEIGHT),
        playback_icon.PLAY,
        1
      ),
      playback_icon.draw_strips(
        strips,
        build_payload(WIDTH, HEIGHT, BAND_COUNT),
        playback_icon.PLAY,
        1
      ),
      'same strips'
    )
  end)

  spec.it('continues across the strips of a clipped picture', function()
    local strip = build_payload(WIDTH, 30, 5)
    local strips = playback_icon.draw_strips(
      { strip, strip },
      build_payload(WIDTH, HEIGHT, BAND_COUNT),
      playback_icon.PLAY,
      1
    ) or {}
    expect.equal(#strips, 2, 'strips')
    expect.truthy(strips[1] ~= strip, 'top half drawn')
    expect.truthy(strips[2] ~= strip, 'bottom half drawn')
    expect.truthy(strips[1] ~= strips[2], 'halves differ')
  end)

  spec.it('stays inside a strip that ends in the middle of a band', function()
    local strip = build_payload(WIDTH, 28, 5)
    local strips = playback_icon.draw_strips(
      { strip, strip },
      build_payload(WIDTH, HEIGHT, BAND_COUNT),
      playback_icon.PLAY,
      1
    ) or {}
    expect.equal(lowest_icon_row(strips[1], 4), 4, 'rows of the strip')
    expect.equal(lowest_icon_row(strips[2], 0), 6, 'whole band')
  end)
end)
