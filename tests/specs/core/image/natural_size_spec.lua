local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local natural_size = require 'scaled_markdown.core.image.natural_size'
local spec = require 'harness.spec'

local JPEG_HEADER = '\255\216'
  .. '\255\224\0\4\0\0'
  .. '\255\196\0\4\0\0'
  .. '\255\192\0\17\8\0\48\0\64\3'
  .. ('\0'):rep(16)
---@type table<string, { reader: string, header: string, width: number, height: number }>
local RASTER_CASES = {
  jpeg = { reader = 'jpeg', header = JPEG_HEADER, width = 64, height = 48 },
  gif = {
    reader = 'gif',
    header = 'GIF89a\90\0\20\1' .. ('\0'):rep(20),
    width = 90,
    height = 276,
  },
  bmp = {
    reader = 'bmp',
    header = 'BM' .. ('\0'):rep(16) .. '\40\0\0\0\30\0\0\0\0\0\0\0',
    width = 40,
    height = 30,
  },
  ['webp extended'] = {
    reader = 'webp',
    header = 'RIFF\0\0\0\0WEBPVP8X' .. ('\0'):rep(8) .. '\39\1\0\29\0\0',
    width = 296,
    height = 30,
  },
  ['webp lossless'] = {
    reader = 'webp',
    header = 'RIFF\0\0\0\0WEBPVP8L\0\0\0\0\47\39\64\7' .. ('\0'):rep(8),
    width = 40,
    height = 30,
  },
  ['webp lossy'] = {
    reader = 'webp',
    header = 'RIFF\0\0\0\0WEBPVP8 ' .. ('\0'):rep(10) .. '\40\64\30\64',
    width = 40,
    height = 30,
  },
}
---@type table<string, [string, number?, number?]>
local SVG_CASES = {
  ['size in pixels'] = { '<svg width="48" height="24px">', 48, 24 },
  ['size in points'] = { '<svg width="36pt" height="72pt">', 48, 96 },
  ['only a view box'] = { '<svg viewBox="0 0 120 60">', 120, 60 },
  ['width and view box'] = { '<svg width="60" viewBox="0 0 120 60">', 60, 30 },
  ['height and view box'] = { '<svg height="30" viewBox="0,0,120,60">', 60, 30 },
  ['percent and view box'] = {
    '<svg width="100%" height="100%" viewBox="0 0 120 60">',
    120,
    60,
  },
  ['after a prolog'] = {
    '<?xml version="1.0"?>\n<!-- a -->\n<svg\n  width="8"\n  height="9">',
    8,
    9,
  },
  ['no size'] = { '<svg xmlns="http://www.w3.org/2000/svg">' },
  ['empty view box'] = { '<svg viewBox="0 0 0 0">' },
}

---@param reader string
---@param header string
---@param version? string
---@param path? string
---@return number? width
---@return number? height
local function read_header(reader, header, version, path)
  local source_path = path or vim.fn.tempname()
  local file = assert(io.open(source_path, 'wb'))
  file:write(header)
  file:close()
  return natural_size.read {
    path = source_path,
    reader = reader,
    version = version or '1',
  }
end

spec.describe('natural_size', function()
  spec.it('reads a PNG', function()
    local path = vim.fn.tempname() .. '.png'
    generated_cache_folder.write_png(path, 320, 200)
    local width, height =
      natural_size.read { path = path, reader = 'png', version = '1' }
    expect.deep_equal({ width, height }, { 320, 200 }, 'size')
  end)

  spec.it('reads the other raster formats from their header', function()
    for name, case in pairs(RASTER_CASES) do
      local width, height = read_header(case.reader, case.header)
      expect.deep_equal({ width, height }, { case.width, case.height }, name)
    end
  end)

  spec.it('reads the size an SVG declares', function()
    for name, case in pairs(SVG_CASES) do
      local width, height = read_header('rsvg', case[1])
      expect.deep_equal({ width, height }, { case[2], case[3] }, name)
    end
  end)

  spec.it('knows no size for a broken or unknown file', function()
    for _, reader in ipairs { 'png', 'jpeg', 'gif', 'bmp', 'webp' } do
      expect.is_nil(read_header(reader, 'GIF89a'), reader .. ' cut short')
    end
    expect.is_nil(
      read_header('webp', 'RIFF\0\0\0\0WEBPABCD' .. ('\0'):rep(16)),
      'other chunk'
    )
    expect.is_nil(read_header('svgz', '\31\139'), 'compressed SVG')
    expect.is_nil(
      natural_size.read { path = '/missing', reader = 'gif', version = '1' },
      'missing file'
    )
  end)

  spec.it('reads a file again after it changes', function()
    local path = vim.fn.tempname()
    read_header('rsvg', '<svg width="4" height="5">', '1', path)
    expect.equal(
      read_header('rsvg', '<svg width="8" height="9">', '1', path),
      4,
      'same version'
    )
    expect.equal(
      read_header('rsvg', '<svg width="8" height="9">', '2', path),
      8,
      'new version'
    )
  end)
end)
