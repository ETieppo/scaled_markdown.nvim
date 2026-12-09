local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local picture_fullscreen =
  require 'scaled_markdown.core.image.picture_fullscreen'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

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
    stub.replace(image_service, 'prepare', function() return true end)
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

  spec.it('stretches a plain picture to the screen', function()
    local requests = stub.spy(image_service, 'request')
    picture_fullscreen.open(PICTURE)
    expect.equal(requests[1][1].width_columns, vim.o.columns, 'full width')
    expect.deep_equal(requests[1][1].source, PICTURE.source, 'same picture')
  end)

  spec.describe('zoomed', function()
    ---@return ImageRequestProps
    local function last_request(requests) return requests[#requests][1] end

    local function answer_with_a_tall_picture()
      stub.replace(
        image_service,
        'request',
        function()
          return {
            positioned_image_id = 1,
            columns = ART_COLUMNS,
            rows = ART_COLUMNS,
            byte_count = 0,
            width = 1,
            height = 1,
          }
        end
      )
    end

    spec.it('shows the picture larger and smaller on + and -', function()
      local requests = stub.spy(image_service, 'request')
      picture_fullscreen.open(PICTURE)
      press '+'
      expect.equal(last_request(requests).width_columns, 25, 'a quarter larger')
      press '2+'
      expect.equal(last_request(requests).width_columns, 39, 'two more steps')
      press '9-'
      expect.equal(
        last_request(requests).width_columns,
        vim.o.columns,
        'fitted again'
      )
    end)

    spec.it(
      'asks for the part of a larger picture that is on screen',
      function()
        answer_with_a_tall_picture()
        local requests = stub.spy(image_service, 'request')
        picture_fullscreen.open(PICTURE)
        press '9+'
        local request = last_request(requests)
        local rows = vim.o.lines - 1
        expect.equal(request.pan.full_columns, request.width_columns, 'width')
        expect.at_least(request.pan.full_columns, vim.o.columns + 1, 'wider')
        expect.equal(request.slice.rows, rows, 'a screen of rows')
        local left_column, top_row =
          request.pan.left_column, request.slice.top_row
        press 'h'
        press 'j'
        request = last_request(requests)
        expect.equal(request.pan.left_column, left_column - 8, 'moved left')
        expect.equal(request.slice.top_row, top_row + 4, 'moved down')
        press '9l'
        press 'k'
        request = last_request(requests)
        expect.equal(
          request.pan.left_column,
          request.pan.full_columns - vim.o.columns,
          'moved to the right edge'
        )
        expect.equal(request.slice.top_row, top_row, 'moved up')
      end
    )

    spec.it('prepares the views around the one shown', function()
      answer_with_a_tall_picture()
      local prepared = stub.spy(image_service, 'prepare')
      picture_fullscreen.open(PICTURE)
      expect.equal(#prepared, 2, 'a size larger and its preview')
      expect.truthy(prepared[1][1].stretch, 'the preview first')
      expect.is_nil(prepared[2][1].stretch, 'then the size itself')
      press '9+'
      expect.equal(
        #prepared,
        2 + 10,
        'eight moves, a size smaller and its preview'
      )
    end)

    spec.it('says that the view roams over a drawing', function()
      answer_with_a_tall_picture()
      local requests = stub.spy(image_service, 'request')
      picture_fullscreen.open {
        source = PICTURE.source,
        is_drawing = true,
      }
      expect.truthy(requests[1][1].is_drawing, 'a drawing')
      expect.is_nil(requests[1][1].roam_rows, 'the fitted picture stays put')
      press '+'
      expect.equal(
        last_request(requests).roam_rows,
        vim.o.lines - 1,
        'roams over a screen of rows'
      )
    end)

    spec.it('shows a stretched preview while a new size is made', function()
      answer_with_a_tall_picture()
      picture_fullscreen.open(PICTURE)
      ---@type ImageRequestProps[]
      local previews = {}
      stub.replace(image_service, 'request', function(request)
        if not request.stretch then return nil end
        previews[#previews + 1] = request
        return {
          positioned_image_id = 2,
          columns = request.stretch.columns,
          rows = request.stretch.rows,
          byte_count = 0,
          width = 1,
          height = 1,
        }
      end)
      press '+'
      local placement =
        image_placement_registry.list(vim.api.nvim_get_current_buf())[1]
      expect.equal(placement.image_id, 2, 'the preview')
      expect.equal(previews[1].width_columns, ART_COLUMNS, 'of the size drawn')
      expect.equal(previews[1].stretch.columns, 25, 'stretched to the new size')
    end)

    spec.it('shows the newest view that is ready while keys repeat', function()
      answer_with_a_tall_picture()
      picture_fullscreen.open(PICTURE)
      press '9+'
      stub.replace(image_service, 'request', function() return nil end)
      ---@type integer[]
      local left_columns = {}
      stub.replace(image_service, 'find', function(request)
        left_columns[#left_columns + 1] = request.pan.left_column
        if #left_columns < 2 then return nil end
        return {
          positioned_image_id = 3,
          columns = 1,
          rows = 1,
          byte_count = 0,
          width = 1,
          height = 1,
        }
      end)
      press 'h'
      press 'h'
      local placement =
        image_placement_registry.list(vim.api.nvim_get_current_buf())[1]
      expect.equal(placement.image_id, 3, 'a view on the way')
      expect.equal(
        left_columns[#left_columns],
        left_columns[#left_columns - 1] + 8,
        'the newer view asked for first'
      )
    end)

    spec.it(
      'keeps the picture on screen while the next one converts',
      function()
        picture_fullscreen.open(PICTURE)
        stub.replace(image_service, 'request', function() return nil end)
        press '+'
        local placement =
          image_placement_registry.list(vim.api.nvim_get_current_buf())[1]
        expect.equal(placement and placement.image_id, 1, 'still shown')
      end
    )

    spec.it('takes the keys that are set, and none', function()
      plugin_session.start {
        renderer = 'plain',
        images = { keys = { zoom_in = '<C-Up>', zoom_out = false } },
      }
      local requests = stub.spy(image_service, 'request')
      picture_fullscreen.open(PICTURE)
      press '<C-Up>'
      expect.equal(last_request(requests).width_columns, 25, 'larger')
      expect.equal(
        vim.fn.maparg('-', 'n', false, true).buffer or 0,
        0,
        'turned off'
      )
    end)

    spec.it('leaves a video at the size of the screen', function()
      local requests = stub.spy(image_service, 'request')
      picture_fullscreen.open {
        source = { path = '/clip.mp4', reader = 'mov', version = '1' },
        motion = { autoplay = false, loop = true },
      }
      local count = #requests
      press '+'
      expect.equal(#requests, count, 'not asked for again')
    end)
  end)

  spec.describe('with a picture that can be drawn again', function()
    local CELL_SIZE = { width = 10, height = 20 }
    ---@type ImageSourceProps
    local LARGER = { path = '/larger.png', reader = 'png', version = '2' }
    ---@type number[]
    local scales

    ---@param width integer
    ---@param height integer
    ---@param answer ImageSourceProps|false|nil
    ---@return PlacedPictureProps
    local function formula(width, height, answer)
      local path = vim.fs.joinpath(vim.fn.tempname(), 'formula.png')
      generated_cache_folder.write_png(path, width, height)
      stub.replace(
        terminal_cell_size,
        'resolve',
        function() return CELL_SIZE end
      )
      scales = {}
      return {
        source = { path = path, reader = 'png', version = '1' },
        enlarge = function(_, scale)
          scales[#scales + 1] = scale
          return answer
        end,
      }
    end

    spec.it('asks for a small one four times larger, unstretched', function()
      local requests = stub.spy(image_service, 'request')
      picture_fullscreen.open(formula(60, 20, LARGER))
      expect.deep_equal(scales, { 4 }, 'scale')
      expect.deep_equal(requests[1][1].source, LARGER, 'the larger picture')
      expect.is_nil(requests[1][1].width_columns, 'at its own size')
    end)

    spec.it('asks for a wide one at the size that fits the screen', function()
      local width = vim.o.columns * CELL_SIZE.width
      picture_fullscreen.open(formula(width * 2, 40, LARGER))
      expect.deep_equal(scales, { 0.5 }, 'scale')
    end)

    spec.it('keeps one that already fits', function()
      local requests = stub.spy(image_service, 'request')
      local width = vim.o.columns * CELL_SIZE.width
      local picture = formula(width - 10, 40, LARGER)
      picture_fullscreen.open(picture)
      expect.equal(#scales, 0, 'not drawn again')
      expect.deep_equal(requests[1][1].source, picture.source, 'same picture')
      expect.is_nil(requests[1][1].width_columns, 'at its own size')
    end)

    spec.it('shows the small one while the larger is drawn', function()
      local requests = stub.spy(image_service, 'request')
      local picture = formula(60, 20, nil)
      picture_fullscreen.open(picture)
      expect.deep_equal(requests[1][1].source, picture.source, 'same picture')
      expect.is_nil(requests[1][1].width_columns, 'not stretched')
    end)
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
