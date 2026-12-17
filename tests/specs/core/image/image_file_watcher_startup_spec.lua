local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local watched_folder = require 'helpers.watched_folder'

local PICTURE = 'cat.png'
local CHECK_WAIT_MS = 1500
local QUIET_WAIT_MS = 900

---@type fun(err: string?, filename: string?)?
local report_event = nil

local function watch_picture() watched_folder.watch(PICTURE) end

spec.describe('image_file_watcher while it starts', function()
  spec.before_each(function()
    stub.replace(vim.uv, 'new_fs_event', function()
      return {
        start = function(_, _, _, on_event)
          report_event = on_event
          return true
        end,
        close = function() end,
      }
    end)
    watched_folder.start 'starting'
  end)

  spec.after_each(watched_folder.stop)

  spec.it('reports a change the system did not announce', function()
    watched_folder.write(PICTURE, 'a')
    watch_picture()
    watched_folder.write(PICTURE, 'ab')
    watched_folder.wait_for_change(CHECK_WAIT_MS)
    expect.equal(watched_folder.change_count, 1, 'changed picture')
  end)

  spec.it('reports a picture that appeared unannounced', function()
    watch_picture()
    watched_folder.write(PICTURE, 'a')
    watched_folder.wait_for_change(CHECK_WAIT_MS)
    expect.equal(watched_folder.change_count, 1, 'new picture')
  end)

  spec.it('reports an announced change only once', function()
    watched_folder.write(PICTURE, 'a')
    watch_picture()
    watched_folder.write(PICTURE, 'ab')
    assert(report_event)(nil, PICTURE)
    vim.wait(QUIET_WAIT_MS)
    expect.equal(watched_folder.change_count, 1, 'reports')
  end)

  spec.it('stays quiet when nothing changed', function()
    watched_folder.write(PICTURE, 'a')
    watch_picture()
    watched_folder.write('notes.txt', 'a')
    vim.wait(QUIET_WAIT_MS)
    expect.equal(watched_folder.change_count, 0, 'unchanged picture')
  end)

  spec.it('forgets a directory it no longer watches', function()
    watch_picture()
    watched_folder.write(PICTURE, 'a')
    watched_folder.release()
    vim.wait(QUIET_WAIT_MS)
    expect.equal(watched_folder.change_count, 0, 'released')
  end)
end)
