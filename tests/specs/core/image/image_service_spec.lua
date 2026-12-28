local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local buffer_factory = require 'helpers.buffer_factory'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_service = require 'scaled_markdown.core.image.image_service'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local plugin_session = require 'helpers.plugin_session'
local environment = require 'helpers.environment'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local MAX_COLUMNS = 80
local CONVERSION_WAIT_MS = 10000
local CELL_WIDTH = 10
local CELL_HEIGHT = 20
local IMAGE_WIDTH = 40
local IMAGE_HEIGHT = 30
local CACHE_CAPACITY = 64
local FAKE_PAYLOAD_WIDTH = 40
local FAKE_PAYLOAD = '\27P0;1;0q"1;1;40;20'
local SIDEWAYS_EXIF_SEGMENT = '\255\225\0\34Exif\0\0'
  .. 'II*\0\8\0\0\0\1\0'
  .. '\18\1\3\0\1\0\0\0\6\0\0\0'
  .. '\0\0\0\0'
local SIXEL_TARGET_PATTERN = '^sixel:(.*)/whole%.six$'
local COPY_TARGET_PATTERN = '^png:(/.*%.png)$'
local SETTLE_MS = 150
local SLICE_ROWS = 4

---@type string[][]
local commands = {}

---@param command string[]
---@param _ vim.SystemOpts
---@param on_exit fun(result: vim.SystemCompleted)
local function fake_run_async(command, _, on_exit)
  commands[#commands + 1] = command
  local copy_path = command[#command]:match(COPY_TARGET_PATTERN)
  if copy_path then
    local file = assert(io.open(copy_path, 'wb'))
    file:write(FAKE_PAYLOAD)
    file:close()
  end
  for _, argument in ipairs(command) do
    local directory = argument:match(SIXEL_TARGET_PATTERN)
    if directory then
      local file = assert(io.open(directory .. '/whole.six', 'wb'))
      file:write(FAKE_PAYLOAD)
      file:close()
    end
  end
  on_exit { code = 0, signal = 0 }
end

---@param max_columns integer
---@return ImageRequestProps
local function fake_request(max_columns)
  return {
    source = { path = '/cat.png', reader = 'png', version = '1' },
    max_columns = max_columns,
    max_rows = MAX_COLUMNS,
  }
end

---@param left_column integer
---@param top_row? integer
---@return ImageRequestProps
local function panned_request(left_column, top_row)
  local request = fake_request(MAX_COLUMNS)
  request.width_columns = MAX_COLUMNS
  request.slice = { top_row = top_row or 0, rows = SLICE_ROWS }
  request.pan = { left_column = left_column, full_columns = MAX_COLUMNS * 2 }
  return request
end

---@param flag string
---@return string[]
local function values_of(flag)
  ---@type string[]
  local values = {}
  for _, command in ipairs(commands) do
    for index, argument in ipairs(command) do
      if argument == flag then values[#values + 1] = command[index + 1] end
    end
  end
  return values
end

---@param number integer
---@return ImageRequestProps
local function numbered_request(number)
  local request = fake_request(MAX_COLUMNS)
  request.source.path = ('/cat-%d.png'):format(number)
  return request
end

---@param request ImageRequestProps
---@return ImageArtProps|false|nil
local function convert(request)
  image_service.request(request)
  vim.wait(
    CONVERSION_WAIT_MS,
    function() return image_service.request(request) ~= nil end
  )
  return image_service.request(request)
end

---@param path string
local function write_sideways_orientation(path)
  local file = assert(io.open(path, 'rb'))
  local content = file:read '*a'
  file:close()
  file = assert(io.open(path, 'wb'))
  file:write(content:sub(1, 2), SIDEWAYS_EXIF_SEGMENT, content:sub(3))
  file:close()
end

local function start_session()
  generated_cache_folder.install()
  plugin_session.start {
    renderer = 'plain',
    terminal = {
      cell_width_pixels = CELL_WIDTH,
      cell_height_pixels = CELL_HEIGHT,
    },
  }
end

local function start_with_fake_magick()
  stub.replace(process_runner, 'run_async', fake_run_async)
  commands = {}
  start_session()
end

spec.describe('image_service', function()
  spec.it('scales a picture to its height at the scale of widths', function()
    start_with_fake_magick()
    local request = fake_request(MAX_COLUMNS)
    request.height_pixels = 40
    convert(request)
    expect.contains(commands[1] or {}, '800x40', 'geometry')
  end)

  spec.it('is unavailable when images are turned off', function()
    plugin_session.start { renderer = 'plain', images = { enabled = false } }
    expect.falsy(image_service.is_available(), 'available')
  end)

  spec.it('measures the converted image in cells', function()
    spec.skip_unless(environment.has_executable 'magick', 'needs ImageMagick')
    start_session()
    local path = vim.fn.tempname() .. '.png'
    vim
      .system({
        'magick',
        '-size',
        ('%dx%d'):format(IMAGE_WIDTH, IMAGE_HEIGHT),
        'xc:red',
        path,
      })
      :wait()
    ---@type ImageRequestProps
    local request = {
      source = { path = path, reader = 'png', version = '0' },
      max_columns = MAX_COLUMNS,
      max_rows = MAX_COLUMNS,
    }
    expect.is_nil(image_service.request(request), 'pending at first')
    vim.wait(
      CONVERSION_WAIT_MS,
      function() return image_service.request(request) ~= nil end
    )
    local art = image_service.request(request)
    vim.fn.delete(path)
    expect.truthy(art, 'converted')
    expect.equal(art and art.columns, IMAGE_WIDTH / CELL_WIDTH, 'columns')
    expect.equal(
      art and art.rows,
      math.ceil(IMAGE_HEIGHT / CELL_HEIGHT),
      'rows'
    )
  end)

  spec.it('reads a file only as its format, with resource limits', function()
    start_with_fake_magick()
    convert(fake_request(MAX_COLUMNS))
    local command = commands[1] or {}
    expect.contains(command, 'png:/cat.png[0]', 'forced reader')
    expect.contains(command, '-limit', 'resource limits')
  end)

  spec.it('magnifies a vector picture only when it has a size', function()
    start_with_fake_magick()
    local request = fake_request(MAX_COLUMNS)
    request.source = { path = '/cat.svg', reader = 'rsvg', version = '1' }
    convert(request)
    expect.falsy(vim.tbl_contains(commands[1], '-density'), 'own size')
    request.width_columns = 20
    convert(request)
    expect.contains(commands[2] or {}, '-density', 'sized')
  end)

  spec.it('turns a photo upright as its metadata says', function()
    spec.skip_unless(environment.has_executable 'magick', 'needs ImageMagick')
    start_session()
    local path = vim.fn.tempname() .. '.jpg'
    vim.system({ 'magick', '-size', '200x100', 'xc:red', path }):wait()
    write_sideways_orientation(path)
    image_service.clear_cache()
    local art = convert {
      source = { path = path, reader = 'jpeg', version = '0' },
      max_columns = MAX_COLUMNS,
      max_rows = MAX_COLUMNS,
    }
    image_service.clear_cache()
    vim.fn.delete(path)
    expect.equal(art and art.columns, 100 / CELL_WIDTH, 'columns')
    expect.equal(art and art.rows, 200 / CELL_HEIGHT, 'rows')
  end)

  spec.it(
    'keeps the last picture of a file while a new size converts',
    function()
      start_with_fake_magick()
      local art = convert(fake_request(MAX_COLUMNS))
      local resized = fake_request(MAX_COLUMNS)
      resized.width_columns = 10
      expect.is_nil(image_service.request(resized), 'new size pending')
      expect.equal(image_service.last_drawn '/cat.png', art, 'old size kept')
      local resized_art = convert(resized)
      expect.equal(
        image_service.last_drawn '/cat.png',
        resized_art,
        'new size once converted'
      )
    end
  )

  spec.it('resizes a wide, tall picture once and cuts its parts', function()
    start_with_fake_magick()
    image_service.clear_cache()
    convert(panned_request(0))
    expect.deep_equal(values_of '-resize', { '1600x' }, 'resized once')
    expect.deep_equal(
      values_of '-crop',
      { '0x80+0+0', '800x80+0+0', '800x20' },
      'band, part, strips'
    )
    commands = {}
    convert(panned_request(8))
    convert(panned_request(8, SLICE_ROWS))
    expect.deep_equal(values_of '-resize', {}, 'not resized again')
    expect.deep_equal(
      values_of '-crop',
      { '800x80+80+0', '800x20', '0x80+0+80', '800x80+80+0', '800x20' },
      'part of the same band, then the band of the next slice'
    )
  end)

  spec.it('converts a moved picture without waiting for a resize', function()
    start_with_fake_magick()
    image_service.clear_cache()
    convert(panned_request(0))
    local moved = panned_request(8)
    expect.is_nil(image_service.request(moved), 'pending')
    vim.wait(
      SETTLE_MS / 2,
      function() return image_service.request(moved) ~= nil end
    )
    expect.truthy(image_service.request(moved), 'ready before the wait ends')
  end)

  spec.it('prepares a picture ahead and leaves the one shown', function()
    start_with_fake_magick()
    image_service.clear_cache()
    local shown = convert(panned_request(0))
    local ahead = panned_request(8)
    image_service.prepare(ahead)
    vim.wait(
      CONVERSION_WAIT_MS,
      function() return #values_of '-colors' == 2 end
    )
    expect.equal(#values_of '-colors', 2, 'converted')
    expect.equal(
      image_service.last_drawn('/cat.png', ahead.slice),
      shown,
      'last drawn'
    )
    commands = {}
    image_service.prepare(ahead)
    expect.truthy(image_service.request(ahead), 'ready when asked for')
    expect.equal(#commands, 0, 'nothing converted twice')
  end)

  spec.it('finds a converted picture without asking for one', function()
    start_with_fake_magick()
    image_service.clear_cache()
    expect.is_nil(image_service.find(panned_request(0)), 'not converted')
    expect.equal(#commands, 0, 'nothing started')
    local shown = convert(panned_request(0))
    expect.equal(image_service.find(panned_request(0)), shown, 'found')
    expect.is_nil(image_service.find(panned_request(8)), 'another view')
  end)

  spec.it('has no last picture for a file never drawn', function()
    start_with_fake_magick()
    expect.is_nil(image_service.last_drawn '/cat.png', 'nothing drawn')
  end)

  spec.it('looks for the converter once until the cache clears', function()
    plugin_session.start { renderer = 'plain' }
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    local lookups = 0
    stub.replace(vim.fn, 'executable', function()
      lookups = lookups + 1
      return 1
    end)
    image_service.clear_cache()
    image_service.is_available()
    image_service.is_available()
    expect.equal(lookups, 1, 'looked up once')
    image_service.clear_cache()
    image_service.is_available()
    expect.equal(lookups, 2, 'looked up again after clearing')
  end)

  spec.it('evicts the least recently used pictures', function()
    start_with_fake_magick()
    local first = numbered_request(1)
    convert(first)
    for number = 2, CACHE_CAPACITY + 5 do
      convert(numbered_request(number))
      image_service.request(first)
    end
    local count = image_cache.usage()
    expect.equal(count, CACHE_CAPACITY, 'cached pictures')
    expect.truthy(image_service.request(first), 'recently used kept')
    expect.is_nil(image_service.request(numbered_request(2)), 'oldest evicted')
  end)

  spec.it('never evicts a picture a visible buffer still needs', function()
    start_with_fake_magick()
    local buf = buffer_factory.from_lines { 'text' }
    local picture_count = CACHE_CAPACITY + 5
    for number = 1, picture_count do
      local request = numbered_request(number)
      request.buf = buf
      convert(request)
    end
    expect.equal(image_cache.usage(), picture_count, 'all kept')
    expect.equal(#commands, picture_count, 'each converted once')
    image_demand.clear(buf)
    convert(numbered_request(picture_count + 1))
    expect.equal(image_cache.usage(), CACHE_CAPACITY, 'trimmed')
  end)

  spec.it('reuses a picture that a resized window still fits', function()
    start_with_fake_magick()
    local art = convert(fake_request(MAX_COLUMNS))
    expect.equal(
      image_service.request(fake_request(MAX_COLUMNS - 10)),
      art,
      'narrower window'
    )
    expect.equal(#commands, 1, 'conversions')
    convert(fake_request(2))
    expect.equal(#commands, 2, 'too narrow for it')
  end)

  spec.it('converts a picture that filled its old window again', function()
    start_with_fake_magick()
    convert(fake_request(FAKE_PAYLOAD_WIDTH / CELL_WIDTH))
    convert(fake_request(MAX_COLUMNS))
    expect.equal(#commands, 2, 'conversions')
  end)

  spec.it('warns about a file once and does not retry each size', function()
    start_with_fake_magick()
    local attempts = 0
    stub.replace(process_runner, 'run_async', function(_, _, on_exit)
      attempts = attempts + 1
      on_exit { code = 1, signal = 0, stderr = 'improper image header' }
    end)
    local warnings = stub.spy(conversion_warning, 'report')
    expect.equal(convert(fake_request(MAX_COLUMNS)), false, 'failed')
    expect.equal(convert(fake_request(MAX_COLUMNS - 1)), false, 'other size')
    expect.equal(attempts, 1, 'attempts')
    expect.deep_equal(
      warnings,
      { { '/cat.png', 'keeps its label', 'improper image header' } },
      'warning'
    )
  end)

  spec.it('plays a video at the configured frame rate', function()
    stub.replace(process_runner, 'run_async', fake_run_async)
    ---@type number?
    local frame_rate = nil
    stub.replace(
      image_animator,
      'start',
      ---@param props ImageAnimatorProps
      function(props) frame_rate = props.encode.video_frame_rate end
    )
    plugin_session.start {
      renderer = 'plain',
      images = { video_frame_rate = 24 },
    }
    image_service.clear_cache()
    local request = fake_request(MAX_COLUMNS)
    request.source = { path = '/clip.mp4', reader = 'mov', version = '1' }
    request.motion = { autoplay = true, loop = false }
    convert(request)
    image_service.clear_cache()
    expect.equal(frame_rate, 24, 'frame rate')
  end)

  spec.it('plays a video in jpeg where the terminal shows it', function()
    stub.replace(process_runner, 'run_async', fake_run_async)
    for _, shows_jpeg in ipairs { true, false } do
      ---@type boolean?
      local is_jpeg = nil
      stub.replace(
        terminal_capability,
        'shows_jpeg',
        function() return shows_jpeg end
      )
      stub.replace(
        image_animator,
        'start',
        ---@param props ImageAnimatorProps
        function(props) is_jpeg = props.encode.is_jpeg end
      )
      image_service.clear_cache()
      local request = fake_request(MAX_COLUMNS)
      request.source = { path = '/clip.mp4', reader = 'mov', version = '1' }
      request.motion = { autoplay = true, loop = false }
      convert(request)
      expect.equal(is_jpeg, shows_jpeg, 'jpeg')
    end
    image_service.clear_cache()
  end)

  spec.it('places only a jpeg video on the screen in kitty', function()
    stub.replace(process_runner, 'run_async', fake_run_async)
    stub.replace(image_animator, 'start', function() end)
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    stub.replace(terminal_capability, 'shows_jpeg', function() return true end)
    stub.replace(
      terminal_capability,
      'keeps_pictures_still',
      function() return false end
    )
    ---@type table<string, boolean>
    local is_sixel_by_path = { ['/clip.mp4'] = true, ['/cat.gif'] = false }
    for path, is_sixel in pairs(is_sixel_by_path) do
      image_service.clear_cache()
      commands = {}
      local request = fake_request(MAX_COLUMNS)
      request.source = { path = path, reader = 'any', version = '1' }
      request.motion = { autoplay = true, loop = false }
      image_service.request(request)
      vim.wait(CONVERSION_WAIT_MS, function() return #commands > 0 end)
      vim.wait(SETTLE_MS)
      local last_command = table.concat(commands[#commands], ' ')
      expect.equal(last_command:find('sixel:', 1, true) ~= nil, is_sixel, path)
    end
    image_service.clear_cache()
  end)

  spec.it('keeps a still jpeg video in the text in kitty', function()
    stub.replace(process_runner, 'run_async', fake_run_async)
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    stub.replace(terminal_capability, 'shows_jpeg', function() return true end)
    stub.replace(
      terminal_capability,
      'keeps_pictures_still',
      function() return false end
    )
    plugin_session.start { renderer = 'plain', images = { animate = false } }
    image_service.clear_cache()
    commands = {}
    local request = fake_request(MAX_COLUMNS)
    request.source = { path = '/clip.mp4', reader = 'mov', version = '1' }
    request.motion = { autoplay = true, loop = false }
    image_service.request(request)
    vim.wait(CONVERSION_WAIT_MS, function() return #commands > 0 end)
    vim.wait(SETTLE_MS)
    local last_command = table.concat(commands[#commands], ' ')
    expect.falsy(last_command:find('sixel:', 1, true), 'not positioned')
    image_service.clear_cache()
  end)

  spec.it('needs a sixel terminal', function()
    plugin_session.start { renderer = 'plain' }
    spec.skip_unless(
      terminal_capability.protocol() ~= 'sixel',
      'this terminal has sixel'
    )
    expect.falsy(image_service.is_available(), 'available')
  end)

  spec.it('converts a picture larger than 16 megapixels', function()
    spec.skip_unless(environment.has_executable 'magick', 'needs ImageMagick')
    local path = vim.fn.tempname() .. '.png'
    local made = vim
      .system({ 'magick', '-size', '5000x4000', 'gradient:red-blue', path })
      :wait()
    expect.equal(made.code, 0, 'test picture made')
    start_session()
    image_service.clear_cache()
    local art = convert {
      source = { path = path, reader = 'png', version = '1' },
      max_columns = MAX_COLUMNS,
      max_rows = MAX_COLUMNS,
    }
    image_service.clear_cache()
    vim.fn.delete(path)
    expect.truthy(art, 'drawn')
  end)
end)
