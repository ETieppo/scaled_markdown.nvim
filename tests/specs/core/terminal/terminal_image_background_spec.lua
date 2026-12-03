local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'

local THEME_BACKGROUND = 0x1c1c1c
local THEME_BACKGROUND_HEX = '#1c1c1c'
local TERMINAL_BACKGROUND_RESPONSE = '\27]11;rgb:1414/1919/1f1f'
local TERMINAL_BACKGROUND_HEX = '#14191f'
local ITERM2_VERSION_RESPONSE = '\27P>|iTerm2 3.7.9\27\\'
local FALLBACK_BACKGROUND_HEX = '#000000'
local CELL_KEEPING_TERM_PROGRAM = 'foot'
local ITERM2_TERM_PROGRAM = 'iTerm.app'

---@type string?
local saved_term_program = nil
---@type vim.api.keyset.get_hl_info
local saved_normal = {}

spec.describe('terminal_image_background', function()
  spec.before_each(function()
    saved_term_program = vim.env.TERM_PROGRAM
    saved_normal = vim.api.nvim_get_hl(0, { name = 'Normal' })
    vim.env.TERM_PROGRAM = CELL_KEEPING_TERM_PROGRAM
    vim.api.nvim_set_hl(0, 'Normal', { bg = THEME_BACKGROUND })
    terminal_query.reset()
  end)

  spec.after_each(function()
    vim.env.TERM_PROGRAM = saved_term_program
    vim.api.nvim_set_hl(
      0,
      'Normal',
      saved_normal --[[@as vim.api.keyset.highlight]]
    )
    terminal_query.reset()
  end)

  spec.it('uses the theme background where cells keep their color', function()
    terminal_query.handle_response(TERMINAL_BACKGROUND_RESPONSE)
    expect.equal(
      terminal_image_background.resolve(),
      THEME_BACKGROUND_HEX,
      'theme'
    )
  end)

  spec.it(
    'falls back to the terminal background when the theme has none',
    function()
      vim.api.nvim_set_hl(0, 'Normal', {})
      terminal_query.handle_response(TERMINAL_BACKGROUND_RESPONSE)
      expect.equal(
        terminal_image_background.resolve(),
        TERMINAL_BACKGROUND_HEX,
        'terminal'
      )
    end
  )

  spec.it(
    'uses the terminal background where images clear their cells',
    function()
      terminal_query.handle_response(TERMINAL_BACKGROUND_RESPONSE)
      terminal_query.handle_response(ITERM2_VERSION_RESPONSE)
      expect.equal(
        terminal_image_background.resolve(),
        TERMINAL_BACKGROUND_HEX,
        'by name'
      )
      terminal_query.reset()
      vim.env.TERM_PROGRAM = ITERM2_TERM_PROGRAM
      terminal_query.handle_response(TERMINAL_BACKGROUND_RESPONSE)
      expect.equal(
        terminal_image_background.resolve(),
        TERMINAL_BACKGROUND_HEX,
        'by TERM_PROGRAM'
      )
    end
  )

  spec.it(
    'falls back to the theme in iTerm2 before the terminal answers',
    function()
      vim.env.TERM_PROGRAM = ITERM2_TERM_PROGRAM
      expect.equal(
        terminal_image_background.resolve(),
        THEME_BACKGROUND_HEX,
        'theme'
      )
    end
  )

  spec.it('falls back to black when no background is known', function()
    vim.api.nvim_set_hl(0, 'Normal', {})
    expect.equal(
      terminal_image_background.resolve(),
      FALLBACK_BACKGROUND_HEX,
      'black'
    )
  end)
end)
