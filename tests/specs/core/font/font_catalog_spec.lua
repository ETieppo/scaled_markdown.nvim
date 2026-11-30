local expect = require 'harness.assertions'
local font_catalog = require 'scaled_markdown.core.font.font_catalog'
local font_catalog_store =
  require 'scaled_markdown.core.font.font_catalog_store'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local NOT_A_FONT = 'not a font'
local SAVE_WAIT_MS = 1000

---@return string
local function create_file()
  local path = vim.fn.tempname()
  local file = assert(io.open(path, 'wb'))
  file:write(NOT_A_FONT)
  file:close()
  return path
end

---@param path string
---@return FontCatalogEntryProps[]
local function build_entries(path)
  return {
    {
      path = path,
      face_index = 0,
      family_names = { 'Stored Family' },
      style_name = 'Regular',
      weight = 400,
      is_italic = false,
    },
  }
end

---@param path string
---@param size_delta integer
---@return FontCatalogRecordProps
local function build_record(path, size_delta)
  local stat = assert(vim.uv.fs_stat(path))
  return {
    mtime = stat.mtime.sec,
    size = stat.size + size_delta,
    entries = build_entries(path),
  }
end

local UNCHANGED_PATH = create_file()
local RESIZED_PATH = create_file()
---@type table<string, FontCatalogRecordProps>
local STORED_RECORDS = {
  [UNCHANGED_PATH] = build_record(UNCHANGED_PATH, 0),
  [RESIZED_PATH] = build_record(RESIZED_PATH, 1),
}

spec.describe('font_catalog', function()
  ---@type table<string, FontCatalogRecordProps>[]
  local saved = {}

  spec.before_each(function()
    saved = {}
    stub.replace(
      font_catalog_store,
      'load',
      function() return STORED_RECORDS end
    )
    stub.replace(
      font_catalog_store,
      'save',
      ---@param records table<string, FontCatalogRecordProps>
      function(records) saved[#saved + 1] = records end
    )
    stub.replace(
      font_catalog,
      'list_files',
      function() return { UNCHANGED_PATH, RESIZED_PATH } end
    )
  end)

  spec.it('serves stored entries of an unchanged font file', function()
    expect.deep_equal(
      font_catalog.read_entries(UNCHANGED_PATH),
      build_entries(UNCHANGED_PATH),
      'stored'
    )
    vim.wait(SAVE_WAIT_MS / 10, function() return false end)
    expect.equal(#saved, 0, 'nothing to save')
  end)

  spec.it('rereads and saves a font file whose size changed', function()
    local size = assert(vim.uv.fs_stat(RESIZED_PATH)).size
    expect.deep_equal(font_catalog.read_entries(RESIZED_PATH), {}, 'reread')
    expect.truthy(
      vim.wait(SAVE_WAIT_MS, function() return #saved == 1 end),
      'saved'
    )
    expect.equal(saved[1][RESIZED_PATH].size, size, 'new size recorded')
    expect.equal(
      saved[1][UNCHANGED_PATH],
      STORED_RECORDS[UNCHANGED_PATH],
      'kept'
    )
  end)
end)
