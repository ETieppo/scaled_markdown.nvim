local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local fake_renderer = require 'helpers.fake_renderer'
local plugin_session = require 'helpers.plugin_session'
local scaled_markdown = require 'scaled_markdown'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local window_geometry = require 'scaled_markdown.core.render.window_geometry'

local MOD_NAME = 'heading'
local NARROW_WINDOW_WIDTH = 2
local DEEPLY_QUOTED_HEADING_COLUMN = 6
local LONG_HEADING_SOURCE = '###### A very long heading source'
local ART_FIRST_LINE_PATTERN = '^#+'
local CURSOR_REVEAL = { cursor_line = true, visual_selection = false }
local ATX_MARKER_PATTERN = '^#+%s*'
---@type string[]
local EDITED_HEADING_LINES = { '# Title', '', 'body' }
---@type string[]
local EDITED_SOURCES = { '# Title e', '# Title ed', '# Title edited' }

---@param buf integer
---@param row integer
---@return ExtmarkEntryProps
local function overlay_on_row(buf, row)
  return extmark_reader.find(
    buf,
    ---@param details vim.api.keyset.set_extmark
    ---@param entry ExtmarkEntryProps
    ---@return boolean
    function(details, entry)
      return entry.row == row and details.virt_text_pos == 'overlay'
    end
  )
end

spec.describe('heading render', function()
  spec.describe('without text art', function()
    spec.before_each(function() plugin_session.start_with_only(MOD_NAME) end)

    spec.it('overlays a single styled line on the heading row', function()
      local buf = plugin_session.render_lines { '# Title' }
      local overlay = overlay_on_row(buf, 0)
      expect.truthy(overlay, 'overlay extmark')
      expect.matches(
        extmark_reader.virt_text_string(overlay.details),
        'Title',
        'text'
      )
      expect.is_nil(overlay.details.virt_lines, 'no extra lines')
    end)

    spec.it('pads the overlay to hide the whole source line', function()
      local buf = plugin_session.render_lines { LONG_HEADING_SOURCE }
      expect.at_least(
        utf8_text.display_width(
          extmark_reader.virt_text_string(overlay_on_row(buf, 0).details)
        ),
        utf8_text.display_width(LONG_HEADING_SOURCE),
        'covers source'
      )
    end)

    spec.it('hides the setext underline line', function()
      local buf = plugin_session.render_lines { 'Title', '=====' }
      expect.truthy(
        extmark_reader.find(
          buf,
          ---@param details vim.api.keyset.set_extmark
          ---@param entry ExtmarkEntryProps
          ---@return boolean
          function(details, entry)
            return entry.row == 1 and details.conceal_lines ~= nil
          end
        ),
        'underline concealed'
      )
    end)

    spec.it('renders nothing for empty headings', function()
      local buf = plugin_session.render_lines { '#', '', '##   ' }
      expect.equal(#extmark_reader.list(buf), 0, 'no extmarks')
    end)

    spec.it('starts at the heading column when there is no icon', function()
      plugin_session.start_with_only(MOD_NAME, { icon = '' })
      local buf = plugin_session.render_lines { '# Title' }
      expect.matches(
        extmark_reader.virt_text_string(overlay_on_row(buf, 0).details),
        '^Title',
        'flush text'
      )
    end)

    spec.it('leaves disabled levels untouched', function()
      plugin_session.start_with_only(MOD_NAME, { h2 = { enabled = false } })
      local buf = plugin_session.render_lines { '# One', '', '## Two' }
      expect.truthy(overlay_on_row(buf, 0), 'h1 rendered')
      expect.equal(#extmark_reader.on_row(buf, 2), 0, 'h2 untouched')
    end)

    spec.it('shows the source of a revealed single line heading', function()
      plugin_session.start_with_only(MOD_NAME, {}, { reveal = CURSOR_REVEAL })
      local buf = plugin_session.render_lines { '# Title' }
      expect.equal(#extmark_reader.list(buf), 0, 'single line heading revealed')
    end)
  end)

  spec.describe('with text art', function()
    spec.before_each(function()
      plugin_session.start_with_only(MOD_NAME, {}, {
        renderer = RENDERER_ENUM.TOILET,
      })
      fake_renderer.install_all_unavailable()
      fake_renderer.install(RENDERER_ENUM.TOILET, {})
    end)

    spec.it(
      'overlays the first art line and adds the rest as virtual lines',
      function()
        local buf = buffer_factory.from_lines { '# Title' }
        expect.truthy(plugin_session.render_until_settled(buf), 'settled')
        local overlay = overlay_on_row(buf, 0)
        expect.truthy(overlay, 'overlay')
        expect.matches(
          extmark_reader.virt_text_string(overlay.details),
          ART_FIRST_LINE_PATTERN,
          'art first line'
        )
        expect.equal(
          #overlay.details.virt_lines,
          fake_renderer.ART_HEIGHT - 1,
          'remaining art lines'
        )
      end
    )

    spec.it('draws no icon column for the default config', function()
      local buf = buffer_factory.from_lines { '# Title' }
      expect.truthy(plugin_session.render_until_settled(buf), 'settled')
      expect.matches(
        extmark_reader.virt_text_string(overlay_on_row(buf, 0).details),
        ART_FIRST_LINE_PATTERN,
        'art at the first column'
      )
    end)

    spec.it('draws a user icon beside the art on its row', function()
      plugin_session.start_with_only(MOD_NAME, {
        [RENDERER_ENUM.TOILET] = { icon = 'X', icon_position = 'bottom' },
      }, { renderer = RENDERER_ENUM.TOILET })
      local buf = buffer_factory.from_lines { '# Title' }
      expect.truthy(plugin_session.render_until_settled(buf), 'settled')
      local overlay = overlay_on_row(buf, 0)
      expect.matches(
        extmark_reader.virt_text_string(overlay.details),
        '^  #',
        'blank column on the first row'
      )
      expect.matches(
        extmark_reader.virt_line_string(
          overlay.details.virt_lines[fake_renderer.ART_HEIGHT - 1]
        ),
        '^X #',
        'icon on the last row'
      )
    end)

    spec.it(
      'keeps blank virtual lines when the art heading is revealed',
      function()
        plugin_session.start_with_only(MOD_NAME, {}, {
          renderer = RENDERER_ENUM.TOILET,
          reveal = CURSOR_REVEAL,
        })
        local buf = buffer_factory.from_lines { '# Title' }
        plugin_session.render_until_settled(buf)
        local placeholder = extmark_reader.on_row(buf, 0)[1]
        expect.truthy(placeholder, 'placeholder')
        expect.is_nil(placeholder.details.virt_text, 'source visible')
        expect.equal(
          #placeholder.details.virt_lines,
          fake_renderer.ART_HEIGHT - 1,
          'height kept'
        )
      end
    )

    spec.it(
      'reuses the drawn art while the revealed heading is edited',
      function()
        plugin_session.start_with_only(MOD_NAME, {}, {
          renderer = RENDERER_ENUM.TOILET,
          reveal = CURSOR_REVEAL,
        })
        local calls = fake_renderer.install(RENDERER_ENUM.TOILET, {})
        local buf = buffer_factory.from_lines(EDITED_HEADING_LINES)
        expect.truthy(plugin_session.render_until_settled(buf), 'settled')
        local settled_call_count = #calls
        for _, edited_source in ipairs(EDITED_SOURCES) do
          vim.api.nvim_buf_set_lines(buf, 0, 1, false, { edited_source })
          plugin_session.render_until_settled(buf)
        end
        expect.equal(#calls, settled_call_count, 'no render while revealed')
        expect.equal(
          #extmark_reader.on_row(buf, 0)[1].details.virt_lines,
          fake_renderer.ART_HEIGHT - 1,
          'height kept'
        )
        buffer_factory.move_cursor_away(buf)
        plugin_session.render_until_settled(buf)
        expect.equal(#calls, settled_call_count + 1, 'one render after leaving')
        expect.equal(
          calls[#calls].text,
          EDITED_SOURCES[#EDITED_SOURCES]:gsub(ATX_MARKER_PATTERN, ''),
          'final text rendered'
        )
      end
    )

    spec.it('drops the reused art once the renderer is plain', function()
      plugin_session.start_with_only(MOD_NAME, {}, {
        renderer = RENDERER_ENUM.TOILET,
        reveal = CURSOR_REVEAL,
      })
      local buf = buffer_factory.from_lines(EDITED_HEADING_LINES)
      plugin_session.render_until_settled(buf)
      scaled_markdown.set_renderer(RENDERER_ENUM.PLAIN)
      plugin_session.render(buf)
      expect.deep_equal(extmark_reader.on_row(buf, 0), {}, 'source only')
    end)

    spec.it(
      'requests art at least one column wide in narrow windows',
      function()
        local calls = stub.spy(text_art_service, 'request')
        local buf = buffer_factory.from_lines { '>   > # Deeply quoted' }
        vim.cmd.vsplit()
        vim.api.nvim_win_set_config(0, { width = NARROW_WINDOW_WIDTH })
        expect.truthy(
          window_geometry.text_area_width(0) < DEEPLY_QUOTED_HEADING_COLUMN,
          'window narrower than the heading column'
        )
        plugin_session.render(buf)
        expect.at_least(#calls, 1, 'requested')
        for _, call in ipairs(calls) do
          expect.at_least(call[3], 1, 'positive width')
        end
      end
    )
  end)
end)
