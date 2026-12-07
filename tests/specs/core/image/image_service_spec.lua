local expect = require 'harness.assertions'
local buffer_factory = require 'helpers.buffer_factory'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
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

---@type string[][]
local commands = {}

---@param command string[]
---@param _ vim.SystemOpts
---@param on_exit fun(result: vim.SystemCompleted)
local function fake_run_async(command, _, on_exit)
  commands[#commands + 1] = command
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

---@param callback fun()
local function with_fake_magick(callback)
  local original_run_async = process_runner.run_async
  process_runner.run_async = fake_run_async
  commands = {}
  plugin_session.start {
    renderer = 'plain',
    terminal = {
      cell_width_pixels = CELL_WIDTH,
      cell_height_pixels = CELL_HEIGHT,
    },
  }
  image_service.clear_cache()
  local ok, err = pcall(callback)
  process_runner.run_async = original_run_async
  image_service.clear_cache()
  if not ok then error(err, 0) end
end

spec.describe('image_service', function()
  spec.it('converts css pixel widths at ten pixels per column', function()
    expect.equal(image_service.parse_width('750', MAX_COLUMNS), 75, 'bare')
    expect.equal(image_service.parse_width('300px', MAX_COLUMNS), 30, 'px')
  end)

  spec.it(
    'converts percentage widths against the available columns',
    function()
      expect.equal(image_service.parse_width('50%', MAX_COLUMNS), 40, 'percent')
    end
  )

  spec.it('ignores widths it cannot read', function()
    expect.is_nil(image_service.parse_width('auto', MAX_COLUMNS), 'auto')
    expect.is_nil(image_service.parse_width(nil, MAX_COLUMNS), 'absent')
  end)

  spec.it('reads a height in css pixels only', function()
    expect.equal(image_service.parse_height '40', 40, 'bare')
    expect.equal(image_service.parse_height '40px', 40, 'px')
    expect.is_nil(image_service.parse_height '50%', 'percent')
    expect.is_nil(image_service.parse_height '0', 'zero')
    expect.is_nil(image_service.parse_height(nil), 'absent')
  end)

  spec.it('scales a picture to its height at the scale of widths', function()
    with_fake_magick(function()
      local request = fake_request(MAX_COLUMNS)
      request.height_pixels = 40
      convert(request)
      expect.contains(commands[1] or {}, '800x40', 'geometry')
    end)
  end)

  spec.it('is unavailable when images are turned off', function()
    plugin_session.start { renderer = 'plain', images = { enabled = false } }
    expect.falsy(image_service.is_available(), 'available')
  end)

  spec.it('measures the converted image in cells', function()
    spec.skip_unless(vim.fn.executable 'magick' == 1, 'magick is not installed')
    plugin_session.start {
      renderer = 'plain',
      terminal = {
        cell_width_pixels = CELL_WIDTH,
        cell_height_pixels = CELL_HEIGHT,
      },
    }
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
    with_fake_magick(function()
      convert(fake_request(MAX_COLUMNS))
      local command = commands[1] or {}
      expect.contains(command, 'png:/cat.png[0]', 'forced reader')
      expect.contains(command, '-limit', 'resource limits')
    end)
  end)

  spec.it('magnifies a vector picture only when it has a size', function()
    with_fake_magick(function()
      local request = fake_request(MAX_COLUMNS)
      request.source = { path = '/cat.svg', reader = 'rsvg', version = '1' }
      convert(request)
      expect.falsy(vim.tbl_contains(commands[1], '-density'), 'own size')
      request.width_columns = 20
      convert(request)
      expect.contains(commands[2] or {}, '-density', 'sized')
    end)
  end)

  spec.it('turns a photo upright as its metadata says', function()
    spec.skip_unless(environment.has_executable 'magick', 'needs ImageMagick')
    plugin_session.start {
      renderer = 'plain',
      terminal = {
        cell_width_pixels = CELL_WIDTH,
        cell_height_pixels = CELL_HEIGHT,
      },
    }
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

  spec.it('converts again once the registry released its picture', function()
    with_fake_magick(function()
      local request = fake_request(MAX_COLUMNS)
      expect.truthy(convert(request), 'converted')
      graphics_image_registry.release_all()
      expect.is_nil(image_service.request(request), 'pending again')
      expect.truthy(convert(request), 'converted again')
    end)
  end)

  spec.it(
    'keeps the last picture of a file while a new size converts',
    function()
      with_fake_magick(function()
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
      end)
    end
  )

  spec.it('has no last picture for a file never drawn', function()
    with_fake_magick(
      function()
        expect.is_nil(image_service.last_drawn '/cat.png', 'nothing drawn')
      end
    )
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
    with_fake_magick(function()
      local first = numbered_request(1)
      convert(first)
      for number = 2, CACHE_CAPACITY + 5 do
        convert(numbered_request(number))
        image_service.request(first)
      end
      local count = image_service.cache_usage()
      expect.equal(count, CACHE_CAPACITY, 'cached pictures')
      expect.truthy(image_service.request(first), 'recently used kept')
      expect.is_nil(
        image_service.request(numbered_request(2)),
        'oldest evicted'
      )
    end)
  end)

  spec.it('never evicts a picture a visible buffer still needs', function()
    with_fake_magick(function()
      local buf = buffer_factory.from_lines { 'text' }
      local picture_count = CACHE_CAPACITY + 5
      for number = 1, picture_count do
        local request = numbered_request(number)
        request.buf = buf
        convert(request)
      end
      expect.equal(image_service.cache_usage(), picture_count, 'all kept')
      expect.equal(#commands, picture_count, 'each converted once')
      image_demand.clear(buf)
      convert(numbered_request(picture_count + 1))
      expect.equal(image_service.cache_usage(), CACHE_CAPACITY, 'trimmed')
    end)
  end)

  spec.it('reuses a picture that a resized window still fits', function()
    with_fake_magick(function()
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
  end)

  spec.it('converts a picture that filled its old window again', function()
    with_fake_magick(function()
      convert(fake_request(FAKE_PAYLOAD_WIDTH / CELL_WIDTH))
      convert(fake_request(MAX_COLUMNS))
      expect.equal(#commands, 2, 'conversions')
    end)
  end)

  spec.it('warns about a file once and does not retry each size', function()
    with_fake_magick(function()
      local attempts = 0
      process_runner.run_async = function(_, _, on_exit)
        attempts = attempts + 1
        on_exit { code = 1, signal = 0, stderr = 'improper image header' }
      end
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
    plugin_session.start {
      renderer = 'plain',
      terminal = {
        cell_width_pixels = CELL_WIDTH,
        cell_height_pixels = CELL_HEIGHT,
      },
    }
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
