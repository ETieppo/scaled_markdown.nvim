local expect = require 'harness.assertions'
local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local spec = require 'harness.spec'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'

local GENERATOR = 'latex'
local PICTURE_BYTES = 24

---@param key string
---@param modified integer
local function store(key, modified)
  local path = generated_cache.path(GENERATOR, key)
  generated_cache_folder.write_png(path, 10, 10)
  vim.uv.fs_utime(path, modified, modified)
end

---@param key string
---@return boolean
local function is_stored(key)
  return vim.uv.fs_stat(generated_cache.path(GENERATOR, key)) ~= nil
end

spec.describe('generated_cache', function()
  spec.before_each(function() generated_cache_folder.install() end)

  spec.it('builds one key for the same parts', function()
    local key = generated_cache.build_key { 'latex', '1', 'x^2' }
    expect.equal(key, generated_cache.build_key { 'latex', '1', 'x^2' }, 'same')
    expect.not_equal(
      key,
      generated_cache.build_key { 'latex', '1', 'x^3' },
      'other text'
    )
    expect.not_equal(
      generated_cache.build_key { 'a', 'bc' },
      generated_cache.build_key { 'ab', 'c' },
      'parts are kept apart'
    )
  end)

  spec.it('keeps a finished picture under its key', function()
    local folder = generated_cache.create_work_folder(GENERATOR)
    local work_path = vim.fs.joinpath(folder, '0001.png')
    generated_cache_folder.write_png(work_path, 10, 10)
    expect.truthy(generated_cache.keep(work_path, GENERATOR, 'key'), 'kept')
    expect.truthy(is_stored 'key', 'stored')
    temporary_directory.remove(folder)
    expect.is_nil(vim.uv.fs_stat(folder), 'work folder')
  end)

  spec.it('moves only a picture that was written', function()
    local folder = generated_cache.create_work_folder(GENERATOR)
    local from = vim.fs.joinpath(folder, 'diagrams-1.png')
    local to = vim.fs.joinpath(folder, '0001.png')
    expect.falsy(generated_cache.move(from, to), 'missing')
    vim.fn.writefile({}, from)
    expect.falsy(generated_cache.move(from, to), 'empty')
    generated_cache_folder.write_png(from, 10, 10)
    expect.truthy(generated_cache.move(from, to), 'written')
    expect.truthy(vim.uv.fs_stat(to), 'moved')
  end)

  spec.it('keeps nothing when no picture was written', function()
    local folder = generated_cache.create_work_folder(GENERATOR)
    local work_path = vim.fs.joinpath(folder, '0001.png')
    expect.falsy(generated_cache.keep(work_path, GENERATOR, 'key'), 'missing')
    vim.fn.writefile({}, work_path)
    expect.falsy(generated_cache.keep(work_path, GENERATOR, 'key'), 'empty')
    expect.falsy(is_stored 'key', 'stored')
  end)

  spec.it('removes the oldest pictures over the budget', function()
    local now = os.time()
    store('old', now - 300)
    store('newer', now - 200)
    store('newest', now - 100)
    generated_cache.prune(GENERATOR, PICTURE_BYTES * 2)
    expect.falsy(is_stored 'old', 'old')
    expect.truthy(is_stored 'newer', 'newer')
    expect.truthy(is_stored 'newest', 'newest')
  end)

  spec.it('removes a work folder left by a session that ended', function()
    local now = os.time()
    local stale = generated_cache.create_work_folder(GENERATOR)
    local fresh = generated_cache.create_work_folder(GENERATOR)
    vim.uv.fs_utime(stale, now - 7200, now - 7200)
    generated_cache.prune(GENERATOR)
    expect.is_nil(vim.uv.fs_stat(stale), 'stale')
    expect.truthy(vim.uv.fs_stat(fresh), 'fresh')
  end)

  spec.it(
    'keeps a picture that was used a moment ago over the budget',
    function()
      local now = os.time()
      store('old', now - 300)
      store('shown', now - 30)
      store('made now', now)
      generated_cache.prune(GENERATOR, PICTURE_BYTES - 1)
      expect.falsy(is_stored 'old', 'old')
      expect.truthy(is_stored 'shown', 'shown')
      expect.truthy(is_stored 'made now', 'made now')
    end
  )

  spec.it('starts a work folder empty', function()
    local folder = generated_cache.create_work_folder(GENERATOR)
    local next_folder = folder:gsub(
      '%d+$',
      function(count) return tostring(tonumber(count) + 1) end
    )
    local leftover = vim.fs.joinpath(next_folder, 'diagrams-1.png')
    generated_cache_folder.write_png(leftover, 10, 10)
    expect.equal(
      generated_cache.create_work_folder(GENERATOR),
      next_folder,
      'the folder a session that ended left behind'
    )
    expect.is_nil(vim.uv.fs_stat(leftover), 'its picture')
  end)
end)
