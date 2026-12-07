local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local picture_fullscreen =
  require 'scaled_markdown.core.image.picture_fullscreen'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local ART_COLUMNS = 20
local ART_ROWS = 4
---@type PlacedPictureProps
local PICTURE =
  { source = { path = '/cat.png', reader = 'png', version = '1' } }

---@param key string
local function press(key) vim.api.nvim_feedkeys(vim.keycode(key), 'xt', false) end

spec.describe('picture_fullscreen', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    stub.replace(
      image_service,
      'request',
      function()
        return {
          positioned_image_id = 1,
          columns = ART_COLUMNS,
          rows = ART_ROWS,
          byte_count = 0,
          width = 1,
          height = 1,
        }
      end
    )
  end)
  spec.after_each(picture_fullscreen.close)

  spec.it('covers the editor and centers the picture', function()
    picture_fullscreen.open(PICTURE)
    local win = vim.api.nvim_get_current_win()
    expect.equal(vim.api.nvim_win_get_width(win), vim.o.columns, 'width')
    local height = vim.api.nvim_win_get_height(win)
    expect.equal(height, vim.o.lines - 1, 'height')
    local placement =
      image_placement_registry.list(vim.api.nvim_get_current_buf())[1]
    expect.equal(
      placement.row,
      math.floor((height - ART_ROWS) / 2),
      'centered down'
    )
    expect.equal(
      placement.col_offset,
      math.floor((vim.o.columns - ART_COLUMNS) / 2),
      'centered across'
    )
  end)

  spec.it('plays a video and leaves a still picture alone', function()
    local requests = stub.spy(image_service, 'request')
    picture_fullscreen.open(PICTURE)
    picture_fullscreen.open {
      source = PICTURE.source,
      motion = { autoplay = false, loop = true },
    }
    expect.equal(requests[1][1].motion, nil, 'still')
    expect.deep_equal(
      requests[#requests][1].motion,
      { loop = true, autoplay = true, is_fullscreen = true },
      'video'
    )
  end)

  for _, key in ipairs { 'f', 'q', '<Esc>' } do
    spec.it('closes with ' .. key, function()
      local window_count = #vim.api.nvim_list_wins()
      picture_fullscreen.open(PICTURE)
      expect.equal(#vim.api.nvim_list_wins(), window_count + 1, 'opened')
      press(key)
      expect.equal(#vim.api.nvim_list_wins(), window_count, 'closed')
    end)
  end

  spec.it('closes when another window takes over', function()
    local window_count = #vim.api.nvim_list_wins()
    local original_win = vim.api.nvim_get_current_win()
    picture_fullscreen.open(PICTURE)
    vim.api.nvim_set_current_win(original_win)
    vim.wait(
      1000,
      function() return #vim.api.nvim_list_wins() == window_count end
    )
    expect.equal(#vim.api.nvim_list_wins(), window_count, 'closed')
  end)
end)
