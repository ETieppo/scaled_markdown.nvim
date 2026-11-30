local expect = require 'harness.assertions'
local font_catalog_store =
  require 'scaled_markdown.core.font.font_catalog_store'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local CACHE_FILE_RELATIVE_PATH = 'scaled_markdown/font_catalog.mpack'
local MAC_ROMAN_FAMILY = 'Caf\142'
local CORRUPT_CONTENT = 'not mpack'
local OTHER_VERSION = 99

---@type table<string, FontCatalogRecordProps>
local RECORDS = {
  ['/fonts/a.ttf'] = {
    mtime = 10,
    size = 20,
    entries = {
      {
        path = '/fonts/a.ttf',
        face_index = 0,
        family_names = { MAC_ROMAN_FAMILY },
        style_name = 'Bold',
        weight = 700,
        is_italic = false,
      },
    },
  },
}

---@return string
local function use_temporary_cache()
  local cache_directory = vim.fn.tempname()
  stub.replace(
    vim.fn,
    'stdpath',
    ---@return string
    function() return cache_directory end
  )
  return vim.fs.joinpath(cache_directory, CACHE_FILE_RELATIVE_PATH)
end

---@param path string
---@param content string
local function write_file(path, content)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  local file = assert(io.open(path, 'wb'))
  file:write(content)
  file:close()
end

spec.describe('font_catalog_store', function()
  spec.it('loads nothing before anything was saved', function()
    use_temporary_cache()
    expect.deep_equal(font_catalog_store.load(), {}, 'empty')
  end)

  spec.it('round-trips records with non UTF-8 names byte for byte', function()
    use_temporary_cache()
    font_catalog_store.save(RECORDS)
    local loaded = font_catalog_store.load()
    local entry = loaded['/fonts/a.ttf'].entries[1]
    expect.equal(entry.family_names[1], MAC_ROMAN_FAMILY, 'family bytes')
    expect.equal(loaded['/fonts/a.ttf'].mtime, 10, 'mtime')
    expect.equal(loaded['/fonts/a.ttf'].size, 20, 'size')
    expect.equal(entry.weight, 700, 'weight')
  end)

  spec.it('ignores a corrupt cache file', function()
    write_file(use_temporary_cache(), CORRUPT_CONTENT)
    expect.deep_equal(font_catalog_store.load(), {}, 'corrupt ignored')
  end)

  spec.it('ignores a cache file of another format version', function()
    write_file(
      use_temporary_cache(),
      vim.mpack.encode { version = OTHER_VERSION, records = RECORDS }
    )
    expect.deep_equal(font_catalog_store.load(), {}, 'other version ignored')
  end)
end)
