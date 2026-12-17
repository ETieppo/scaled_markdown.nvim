local expect = require 'harness.assertions'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local BUFFER = 1
local PICTURE = 'cat.png'
local CHECK_WAIT_MS = 1500
local QUIET_WAIT_MS = 900

local directory = ''
local change_count = 0
---@type fun(err: string?, filename: string?)?
local report_event = nil

---@param name string
---@param content string
local function write(name, content)
  local file = assert(io.open(vim.fs.joinpath(directory, name), 'wb'))
  file:write(content)
  file:close()
end

local function watch_picture()
  image_file_watcher.add(BUFFER, vim.fs.joinpath(directory, PICTURE))
  image_file_watcher.sync()
end

spec.describe('image_file_watcher while it starts', function()
  spec.before_each(function()
    directory = vim.uv.fs_realpath(vim.fn.tempname():match '^(.*)/')
      .. '/starting'
    vim.fn.mkdir(directory, 'p')
    change_count = 0
    stub.replace(vim.uv, 'new_fs_event', function()
      return {
        start = function(_, _, _, on_event)
          report_event = on_event
          return true
        end,
        close = function() end,
      }
    end)
    image_file_watcher.reset()
    image_file_watcher.set_listener(
      function() change_count = change_count + 1 end
    )
  end)

  spec.after_each(function()
    image_file_watcher.reset()
    vim.fn.delete(directory, 'rf')
  end)

  spec.it('reports a change the system did not announce', function()
    write(PICTURE, 'a')
    watch_picture()
    write(PICTURE, 'ab')
    vim.wait(CHECK_WAIT_MS, function() return change_count > 0 end)
    expect.equal(change_count, 1, 'changed picture')
  end)

  spec.it('reports a picture that appeared unannounced', function()
    watch_picture()
    write(PICTURE, 'a')
    vim.wait(CHECK_WAIT_MS, function() return change_count > 0 end)
    expect.equal(change_count, 1, 'new picture')
  end)

  spec.it('reports an announced change only once', function()
    write(PICTURE, 'a')
    watch_picture()
    write(PICTURE, 'ab')
    assert(report_event)(nil, PICTURE)
    vim.wait(QUIET_WAIT_MS)
    expect.equal(change_count, 1, 'reports')
  end)

  spec.it('stays quiet when nothing changed', function()
    write(PICTURE, 'a')
    watch_picture()
    write('notes.txt', 'a')
    vim.wait(QUIET_WAIT_MS)
    expect.equal(change_count, 0, 'unchanged picture')
  end)

  spec.it('forgets a directory it no longer watches', function()
    watch_picture()
    write(PICTURE, 'a')
    image_file_watcher.clear(BUFFER)
    image_file_watcher.sync()
    vim.wait(QUIET_WAIT_MS)
    expect.equal(change_count, 0, 'released')
  end)
end)
