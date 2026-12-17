local expect = require 'harness.assertions'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local spec = require 'harness.spec'
local watched_folder = require 'helpers.watched_folder'

local BUFFER = 1
local OTHER_BUFFER = 2
local CHANGE_WAIT_MS = 2000
local QUIET_WAIT_MS = 400

---@return boolean
local function wait_for_change()
  return watched_folder.wait_for_change(CHANGE_WAIT_MS)
end

spec.describe('image_file_watcher', function()
  spec.before_each(function() watched_folder.start 'watched' end)

  spec.after_each(watched_folder.stop)

  spec.it('reports a changed picture', function()
    watched_folder.write('cat.png', 'a')
    watched_folder.watch 'cat.png'
    watched_folder.write('cat.png', 'ab')
    expect.truthy(wait_for_change(), 'reported')
  end)

  spec.it('reports a picture that appears', function()
    watched_folder.watch 'cat.png'
    watched_folder.write('cat.png', 'a')
    expect.truthy(wait_for_change(), 'reported')
  end)

  spec.it('reports a picture replaced by a rename', function()
    watched_folder.write('cat.png', 'a')
    watched_folder.watch 'cat.png'
    watched_folder.write('cat.png.tmp', 'ab')
    vim.uv.fs_rename(
      watched_folder.path 'cat.png.tmp',
      watched_folder.path 'cat.png'
    )
    expect.truthy(wait_for_change(), 'reported')
  end)

  spec.it('reports a burst of writes once', function()
    watched_folder.watch 'cat.png'
    for size = 1, 5 do
      watched_folder.write('cat.png', ('a'):rep(size))
      vim.wait(20)
    end
    expect.truthy(wait_for_change(), 'reported')
    vim.wait(QUIET_WAIT_MS)
    expect.equal(watched_folder.change_count, 1, 'reports')
  end)

  spec.it('ignores the other files of the directory', function()
    watched_folder.write('cat.png', 'a')
    watched_folder.watch 'cat.png'
    vim.wait(QUIET_WAIT_MS)
    watched_folder.change_count = 0
    watched_folder.write('notes.txt', 'a')
    vim.wait(QUIET_WAIT_MS)
    expect.equal(watched_folder.change_count, 0, 'reports')
  end)

  spec.it('watches a directory while any buffer needs it', function()
    watched_folder.watch('cat.png', BUFFER)
    watched_folder.watch('cat.png', OTHER_BUFFER)
    watched_folder.release(BUFFER)
    expect.equal(#image_file_watcher.watched_directories(), 1, 'still needed')
    watched_folder.release(OTHER_BUFFER)
    expect.equal(#image_file_watcher.watched_directories(), 0, 'released')
  end)
end)
