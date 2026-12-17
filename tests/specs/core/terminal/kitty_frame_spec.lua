local expect = require 'harness.assertions'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local spec = require 'harness.spec'

local IMAGE_ID = 4242
local PNG = 'png content'
local LARGE_PNG = ('x'):rep(7000)
local RECT = { left = 12, top = 34, width = 2, height = 1 }

---@param sequence string
---@return string[] controls
---@return string content
local function decode(sequence)
  ---@type string[]
  local controls = {}
  ---@type string[]
  local chunks = {}
  for control, chunk in sequence:gmatch '\27_G([^;]*);([^\27]*)\27\\' do
    controls[#controls + 1] = control
    chunks[#chunks + 1] = chunk
  end
  return controls, vim.base64.decode(table.concat(chunks))
end

spec.describe('kitty_frame', function()
  spec.it('replaces the picture the terminal already shows', function()
    local controls, content = decode(kitty_frame.build(IMAGE_ID, PNG, 300, 200))
    expect.deep_equal(
      controls,
      { 'a=f,i=4242,r=1,X=1,f=100,s=300,v=200,t=d,q=2,m=0' },
      'control'
    )
    expect.equal(content, PNG, 'content')
  end)

  spec.it('names the action in every chunk', function()
    local controls, content =
      decode(kitty_frame.build(IMAGE_ID, LARGE_PNG, 300, 200))
    expect.equal(#controls, 3, 'chunks')
    expect.equal(controls[2], 'a=f,q=2,m=1', 'next')
    expect.equal(controls[3], 'a=f,q=2,m=0', 'last')
    expect.equal(content, LARGE_PNG, 'content')
  end)

  spec.it('blends pixels over a part of the picture', function()
    local pixels = ('\1\2\3\4'):rep(2)
    local controls, content =
      decode(kitty_frame.build_overlay(IMAGE_ID, pixels, RECT))
    expect.deep_equal(
      controls,
      { 'a=f,i=4242,r=1,f=32,s=2,v=1,x=12,y=34,t=d,q=2,m=0' },
      'control'
    )
    expect.equal(content, pixels, 'pixels')
  end)

  spec.it('reads back the picture and the size of a frame', function()
    expect.deep_equal(
      { kitty_frame.read(kitty_frame.build(IMAGE_ID, PNG, 300, 200)) },
      { IMAGE_ID, 300, 200 },
      'frame'
    )
    expect.is_nil(kitty_frame.read '\27Pq#0~\27\\', 'sixel')
  end)
end)
