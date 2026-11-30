local conceal_reader = require 'helpers.conceal_reader'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'image'
local LINE = 'see ![A cat](./cat.png) here'
local DESCRIPTION_GROUP = 'ScaledMarkdownImageDescription'
local ICON_GROUP = 'ScaledMarkdownImageIcon'
local IMAGE_COLUMN = 4
local CUSTOM_ICON = '[img] '

spec.describe('image render', function()
  spec.it('shows only the description behind an icon', function()
    local buf = plugin_session.render_only(MOD_NAME, { LINE })
    local mod_config = plugin_session.mod_config(MOD_NAME) --[[@as ImageConfigProps]]
    expect.equal(conceal_reader.visible_text(buf, 0), 'see A cat here', 'text')
    local icon = extmark_reader.find(buf, extmark_predicates.is_inline)
    expect.equal(icon.col, IMAGE_COLUMN, 'icon column')
    expect.deep_equal(
      icon.details.virt_text,
      { { mod_config.icon, ICON_GROUP } },
      'icon chunk'
    )
  end)

  spec.it(
    'highlights the description',
    function()
      expect.equal(
        conceal_reader.highlighted_text(
          plugin_session.render_only(MOD_NAME, { LINE }),
          0,
          DESCRIPTION_GROUP
        ),
        'A cat',
        'description'
      )
    end
  )

  spec.it(
    'skips images without a description',
    function()
      expect.equal(
        #extmark_reader.list(
          plugin_session.render_only(MOD_NAME, { '![](./cat.png)' })
        ),
        0,
        'nothing rendered'
      )
    end
  )

  spec.it('uses the configured icon', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { LINE },
      { icon = CUSTOM_ICON }
    )
    expect.equal(
      extmark_reader.find(buf, extmark_predicates.is_inline).details.virt_text[1][1],
      CUSTOM_ICON,
      'custom icon'
    )
  end)
end)
