local expect = require 'harness.assertions'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local spec = require 'harness.spec'

local BUFFER = 1
local OTHER_BUFFER = 2
local CHANGE_WAIT_MS = 2000
local QUIET_WAIT_MS = 400

local directory = ''
local change_count = 0

---@param name string
---@param content string
local function write(name, content)
  local file = assert(io.open(vim.fs.joinpath(directory, name), 'wb'))
  file:write(content)
  file:close()
end

---@param name string
---@param buf? integer
local function watch(name, buf)
  image_file_watcher.add(buf or BUFFER, vim.fs.joinpath(directory, name))
  image_file_watcher.sync()
end

---@return boolean
local function wait_for_change()
  return (vim.wait(CHANGE_WAIT_MS, function() return change_count > 0 end))
end

spec.describe('image_file_watcher', function()
  spec.before_each(function()
    directory = vim.uv.fs_realpath(vim.fn.tempname():match '^(.*)/')
      .. '/watched'
    vim.fn.mkdir(directory, 'p')
    change_count = 0
    image_file_watcher.reset()
    image_file_watcher.set_listener(
      function() change_count = change_count + 1 end
    )
  end)

  spec.after_each(function()
    image_file_watcher.reset()
    vim.fn.delete(directory, 'rf')
  end)

  spec.it('reports a changed picture', function()
    write('cat.png', 'a')
    watch 'cat.png'
    write('cat.png', 'ab')
    expect.truthy(wait_for_change(), 'reported')
  end)

  spec.it('reports a picture that appears', function()
    watch 'cat.png'
    write('cat.png', 'a')
    expect.truthy(wait_for_change(), 'reported')
  end)

  spec.it('reports a picture replaced by a rename', function()
    write('cat.png', 'a')
    watch 'cat.png'
    write('cat.png.tmp', 'ab')
    vim.uv.fs_rename(
      vim.fs.joinpath(directory, 'cat.png.tmp'),
      vim.fs.joinpath(directory, 'cat.png')
    )
    expect.truthy(wait_for_change(), 'reported')
  end)

  spec.it('reports a burst of writes once', function()
    watch 'cat.png'
    for size = 1, 5 do
      write('cat.png', ('a'):rep(size))
      vim.wait(20)
    end
    expect.truthy(wait_for_change(), 'reported')
    vim.wait(QUIET_WAIT_MS)
    expect.equal(change_count, 1, 'reports')
  end)

  spec.it('ignores the other files of the directory', function()
    write('cat.png', 'a')
    watch 'cat.png'
    vim.wait(QUIET_WAIT_MS)
    change_count = 0
    write('notes.txt', 'a')
    vim.wait(QUIET_WAIT_MS)
    expect.equal(change_count, 0, 'reports')
  end)

  spec.it('watches a directory while any buffer needs it', function()
    watch('cat.png', BUFFER)
    watch('cat.png', OTHER_BUFFER)
    image_file_watcher.clear(BUFFER)
    image_file_watcher.sync()
    expect.equal(#image_file_watcher.watched_directories(), 1, 'still needed')
    image_file_watcher.clear(OTHER_BUFFER)
    image_file_watcher.sync()
    expect.equal(#image_file_watcher.watched_directories(), 0, 'released')
  end)
end)
