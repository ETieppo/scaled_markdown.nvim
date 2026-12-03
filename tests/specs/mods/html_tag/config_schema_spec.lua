local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'html_tag'
---@type string[]
local LINES = { '<a href="x">site</a> <kbd>K</kbd> <img src="a.png" alt="A">' }

---@param mod_config table<string, any>
---@return string[]
local function inline_texts(mod_config)
  local buf = plugin_session.render_only(MOD_NAME, LINES, mod_config)
  return vim.tbl_map(
    ---@param entry ExtmarkEntryProps
    ---@return string
    function(entry) return extmark_reader.virt_text_string(entry.details) end,
    extmark_reader.find_all(buf, extmark_predicates.is_inline)
  )
end

spec.describe('html_tag config', function()
  spec.it(
    'keeps the element defaults',
    function()
      expect.deep_equal(
        inline_texts {},
        { '🔗', ' ', ' ', '▣ A' },
        'link icon, kbd padding and image icon'
      )
    end
  )

  spec.it(
    'applies a user global icon to every element',
    function()
      expect.deep_equal(
        inline_texts { icon = '@' },
        { '@', '@', ' ', ' ', '@A' },
        'global icon'
      )
    end
  )

  spec.it(
    'lets an element override the global keys',
    function()
      expect.deep_equal(
        inline_texts { icon = '@', elements = { kbd = { icon = '' } } },
        { '@', ' ', ' ', '@A' },
        'kbd without icon'
      )
    end
  )

  spec.it(
    'leaves disabled elements untouched',
    function()
      expect.deep_equal(
        inline_texts { elements = { img = { enabled = false } } },
        { '🔗', ' ', ' ' },
        'image untouched'
      )
    end
  )

  spec.it('maps the legacy icon keys', function()
    expect.deep_equal(
      inline_texts { link_icon = 'L', image_icon = 'I ' },
      { 'L', ' ', ' ', 'I A' },
      'legacy icons'
    )
    local mod_config = plugin_session.mod_config(MOD_NAME) --[[@as HtmlRenderConfigProps]]
    expect.is_nil(mod_config.link_icon, 'legacy key removed')
  end)
end)
