local cut_source = require 'scaled_markdown.core.image.cut_source'
local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local WAIT_MS = 2000
local BAND_SETTLE_MS = 30
---@type ImageSourceProps
local SOURCE = { path = '/diagram.png', reader = 'png', version = '1' }
local COPY_BYTES = 'png'

---@type string[][]
local commands = {}
---@type table<integer, boolean>
local fails_by_run = {}

---@param command string[]
---@param _ vim.SystemOpts
---@param on_exit fun(result: vim.SystemCompleted)
local function fake_run_async(command, _, on_exit)
  commands[#commands + 1] = command
  if fails_by_run[#commands] then return on_exit { code = 1, signal = 0 } end
  local file = assert(io.open((command[#command]:gsub('^png8?:', '')), 'wb'))
  file:write(COPY_BYTES)
  file:close()
  on_exit { code = 0, signal = 0 }
end

---@param overrides table<string, any>
---@return ImageBoxProps
local function build_box(overrides)
  ---@type ImageBoxProps
  local box = { source_key = 'k', is_filled = true, width = 900, height = 400 }
  return vim.tbl_extend('force', box, overrides)
end

---@param box ImageBoxProps
---@param is_ahead? boolean
---@return ImageSourceProps source
---@return ImageBoxProps read_box
local function resolve(box, is_ahead)
  ---@type ImageSourceProps
  local source
  ---@type ImageBoxProps
  local read_box
  local is_done = false
  cut_source.resolve(SOURCE, box, function(resolved_source, resolved_box)
    source, read_box = resolved_source, resolved_box
    is_done = true
  end, is_ahead)
  vim.wait(WAIT_MS, function() return is_done end)
  return source, read_box
end

---@param command string[]
---@param flag string
---@return string?
local function value_of(command, flag)
  for index, argument in ipairs(command) do
    if argument == flag then return command[index + 1] end
  end
  return nil
end

spec.describe('cut_source', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    stub.replace(process_runner, 'run_async', fake_run_async)
    generated_cache_folder.install()
    commands = {}
    fails_by_run = {}
  end)

  spec.it('says which boxes are cut out of a larger picture', function()
    expect.falsy(cut_source.is_cut(build_box {}), 'whole picture')
    expect.truthy(cut_source.is_cut(build_box { slice_top = 0 }), 'slice')
    expect.truthy(cut_source.is_cut(build_box { pan_left = 0 }), 'wide')
  end)

  spec.it('copies a picture much larger than it is shown', function()
    local path = vim.fs.joinpath(vim.fn.tempname(), 'large.png')
    generated_cache_folder.write_png(path, 1800, 600)
    ---@type ImageSourceProps
    local large = { path = path, reader = 'png', version = '1' }
    expect.truthy(cut_source.is_worth_a_copy(large, build_box {}), 'twice')
    expect.falsy(
      cut_source.is_worth_a_copy(large, build_box { width = 901 }),
      'less than twice'
    )
    large.reader = 'jpeg'
    expect.falsy(cut_source.is_worth_a_copy(large, build_box {}), 'not a PNG')
    expect.truthy(
      cut_source.is_worth_a_copy(large, build_box { slice_top = 0 }),
      'cut'
    )
  end)

  spec.it('reads a whole picture from its copy without cutting', function()
    local source, read_box = resolve(build_box {})
    expect.equal(#commands, 1, 'runs')
    expect.equal(value_of(commands[1], '-resize'), '900x400', 'resized')
    expect.not_equal(source.path, SOURCE.path, 'the copy')
    expect.truthy(read_box.is_sized, 'not resized again')
    expect.is_nil(read_box.slice_top, 'not cut')
  end)

  spec.it('resizes a tall picture once for all of its slices', function()
    local source, read_box = resolve(build_box { slice_top = 0 })
    local second_source, second_box = resolve(build_box { slice_top = 400 })
    expect.equal(#commands, 1, 'runs')
    expect.equal(value_of(commands[1], '-resize'), '900x', 'resized')
    expect.equal(source.path, second_source.path, 'same copy')
    expect.not_equal(source.path, SOURCE.path, 'not the source')
    expect.truthy(read_box.is_sized, 'first slice not resized again')
    expect.equal(second_box.slice_top, 400, 'second slice cut from the copy')
  end)

  spec.it('cuts a band for a slice of a wide picture', function()
    local box = build_box { slice_top = 800, pan_left = 0, full_width = 1950 }
    local source, read_box = resolve(box)
    expect.equal(#commands, 2, 'the whole, then the band')
    expect.equal(value_of(commands[1], '-resize'), '1950x', 'whole')
    expect.equal(value_of(commands[2], '-crop'), '0x400+0+800', 'band')
    expect.contains(commands[2], 'png:' .. resolve(build_box {
      slice_top = 0,
      full_width = 1950,
    }).path, 'cut from the whole')
    expect.not_equal(source.path, SOURCE.path, 'the band is read')
    expect.equal(read_box.slice_top, 0, 'band starts at its own top')
    expect.equal(read_box.pan_left, 0, 'pan kept')
    expect.truthy(read_box.is_sized, 'not resized again')
  end)

  spec.it('reads another part of the same band without a run', function()
    local box = build_box { slice_top = 800, pan_left = 0, full_width = 1950 }
    local source = resolve(box)
    box.pan_left = 80
    local moved_source, moved_box = resolve(box)
    expect.equal(#commands, 2, 'runs')
    expect.equal(moved_source.path, source.path, 'same band')
    expect.equal(moved_box.pan_left, 80, 'moved')
  end)

  spec.it('gives a drawing one palette for all of its parts', function()
    local box = build_box { slice_top = 800, pan_left = 0, full_width = 1950 }
    resolve(box)
    box.is_drawing = true
    resolve(box)
    expect.equal(#commands, 4, 'its own whole and band')
    expect.is_nil(value_of(commands[1], '-remap'), 'a photo keeps its colors')
    expect.equal(value_of(commands[3], '-remap'), 'mpr:palette', 'whole')
    expect.equal(value_of(commands[3], '-colors'), '256', 'palette size')
    expect.equal(commands[3][#commands[3]]:sub(1, 5), 'png8:', 'whole file')
    expect.equal(commands[4][#commands[4]]:sub(1, 5), 'png8:', 'band file')
    expect.is_nil(value_of(commands[4], '-remap'), 'the band keeps them')
  end)

  spec.describe('for a view that roams', function()
    ---@param slice_top integer
    ---@param overrides? table<string, any>
    ---@return ImageBoxProps
    local function build_view(slice_top, overrides)
      return build_box(vim.tbl_extend('force', {
        slice_top = slice_top,
        pan_left = 0,
        full_width = 1950,
        roam_height = 400,
      }, overrides or {}))
    end

    spec.it('cuts a band a screen and a half tall, on a grid', function()
      local source, read_box = resolve(build_view(700), true)
      expect.equal(value_of(commands[2], '-crop'), '0x600+0+600', 'band')
      expect.equal(read_box.slice_top, 100, 'top inside the band')
      local moved_source, moved_box = resolve(build_view(780), true)
      expect.equal(#commands, 2, 'no run for a view in the same band')
      expect.equal(moved_source.path, source.path, 'same band')
      expect.equal(moved_box.slice_top, 180, 'moved down')
      resolve(build_view(800), true)
      expect.equal(value_of(commands[3], '-crop'), '0x600+0+800', 'next band')
    end)

    spec.it('reads the whole at once when a wanted band is missing', function()
      local whole = resolve(build_box { slice_top = 0, full_width = 1950 })
      local source, read_box = resolve(build_view(700))
      expect.equal(source.path, whole.path, 'read from the whole')
      expect.equal(read_box.slice_top, 700, 'top inside the whole')
      expect.equal(value_of(commands[2], '-crop'), '0x600+0+600', 'band made')
      vim.wait(BAND_SETTLE_MS)
      local next_source, next_box = resolve(build_view(700))
      expect.not_equal(next_source.path, whole.path, 'the band, next time')
      expect.equal(next_box.slice_top, 100, 'top inside the band')
      expect.equal(#commands, 2, 'runs')
    end)

    spec.it('cuts a band for a picture no wider than the screen', function()
      local _, read_box = resolve(
        build_box {
          slice_top = 700,
          roam_height = 400,
        },
        true
      )
      expect.equal(value_of(commands[2], '-crop'), '0x600+0+600', 'band')
      expect.equal(read_box.slice_top, 100, 'top inside the band')
    end)

    spec.it('reads a part taller than a band from the whole', function()
      local whole = resolve(build_box { slice_top = 0, full_width = 1950 })
      local source, read_box = resolve(build_view(380, { height = 500 }), true)
      expect.equal(#commands, 1, 'no band')
      expect.equal(source.path, whole.path, 'the whole')
      expect.equal(read_box.slice_top, 380, 'top inside the whole')
    end)
  end)

  spec.it('reads a wide picture of one piece from the whole', function()
    local box = build_box { pan_left = 80, full_width = 1950 }
    local _, read_box = resolve(box)
    expect.equal(#commands, 1, 'runs')
    expect.is_nil(read_box.slice_top, 'no slice')
    expect.equal(read_box.pan_left, 80, 'pan kept')
  end)

  spec.it('reads the source itself when the copy fails', function()
    fails_by_run[1] = true
    local box = build_box { slice_top = 400 }
    local source, read_box = resolve(box)
    expect.deep_equal(source, SOURCE, 'source')
    expect.deep_equal(read_box, box, 'box')
  end)

  spec.it('cuts from the whole when the band fails', function()
    fails_by_run[2] = true
    local box = build_box { slice_top = 800, pan_left = 80, full_width = 1950 }
    local source, read_box = resolve(box)
    expect.not_equal(source.path, SOURCE.path, 'the whole')
    expect.equal(read_box.slice_top, 800, 'slice cut from the whole')
    expect.truthy(read_box.is_sized, 'not resized again')
  end)

  spec.it('leaves the box it was given alone', function()
    local box = build_box { slice_top = 800, pan_left = 0, full_width = 1950 }
    resolve(box)
    expect.is_nil(box.is_sized, 'is_sized')
    expect.equal(box.slice_top, 800, 'slice_top')
  end)
end)
