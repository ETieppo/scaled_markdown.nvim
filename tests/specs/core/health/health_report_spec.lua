local expect = require 'harness.assertions'
local mod_registry = require 'scaled_markdown.core.registry.mod_registry'
local spec = require 'harness.spec'
local plugin_session = require 'helpers.plugin_session'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local HEALTH_COMMAND = 'checkhealth scaled_markdown'
local HEALTH_WAIT_MS = 5000
local REPORT_END_MARKER = 'cell size'
local MISSING_COMMAND = 'scaled-markdown-missing-converter'
local LINE_SEPARATOR = '\n'
local MOD_HEALTH_MESSAGE = 'health of the probe mod'
---@type string[]
local REPORTED_RENDERERS = {
  'graphics',
  'typeface',
  'toilet',
  'figlet',
}

---@return string
local function read_current_buffer()
  return table.concat(
    vim.api.nvim_buf_get_lines(0, 0, -1, false),
    LINE_SEPARATOR
  )
end

---@return string
local function run_health()
  vim.cmd(HEALTH_COMMAND)
  vim.wait(
    HEALTH_WAIT_MS,
    ---@return boolean
    function() return read_current_buffer():find(REPORT_END_MARKER) ~= nil end
  )
  return read_current_buffer()
end

spec.describe('health_report', function()
  spec.it('reports parsers, renderers and terminal support', function()
    plugin_session.start()
    local report = run_health()
    expect.matches(report, "treesitter parser 'markdown' found", 'markdown')
    expect.matches(
      report,
      "treesitter parser 'markdown_inline' found",
      'inline parser'
    )
    expect.matches(report, 'configured renderer: plain', 'configured renderer')
    for _, renderer in ipairs(REPORTED_RENDERERS) do
      expect.matches(report, ("renderer '%s'"):format(renderer), renderer)
    end
    expect.matches(report, REPORT_END_MARKER, 'cell size line')
  end)

  spec.it('says whether pictures can be converted', function()
    plugin_session.start {
      renderer = 'plain',
      images = { command = vim.v.progpath },
    }
    expect.matches(
      run_health(),
      ("picture converter '%s' found"):format(vim.pesc(vim.v.progpath)),
      'converter found'
    )
    vim.cmd 'tabclose'
    plugin_session.start {
      renderer = 'plain',
      images = { command = MISSING_COMMAND },
    }
    expect.matches(
      run_health(),
      ("picture converter '%s' not found"):format(vim.pesc(MISSING_COMMAND)),
      'converter missing'
    )
  end)

  spec.it('notes pictures off sixel without warning', function()
    plugin_session.start { renderer = 'plain' }
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    local report = run_health()
    expect.matches(report, 'pictures need sixel', 'noted')
    expect.falsy(
      report:find('WARNING pictures need sixel', 1, true),
      'not a warning'
    )
  end)

  spec.it('says whether videos can be read', function()
    plugin_session.start {
      renderer = 'plain',
      images = { ffmpeg = vim.v.progpath },
    }
    expect.matches(
      run_health(),
      ("video reader '%s' found"):format(vim.pesc(vim.v.progpath)),
      'reader found'
    )
    vim.cmd 'tabclose'
    plugin_session.start {
      renderer = 'plain',
      images = { ffmpeg = MISSING_COMMAND },
    }
    expect.matches(
      run_health(),
      ("video reader '%s' not found"):format(vim.pesc(MISSING_COMMAND)),
      'reader missing'
    )
  end)

  spec.it('lets each enabled mod report its own health', function()
    plugin_session.start()
    ---@type ModConfigProps[]
    local checked_configs = {}
    ---@param name string
    ---@return RegisteredModProps
    local function probe_mod(name)
      return {
        props = {
          name = name,
          language = 'markdown',
          query = '',
          default_config = {},
          render = function() end,
          check_health = function(mod_config)
            checked_configs[#checked_configs + 1] = mod_config
            vim.health.ok(MOD_HEALTH_MESSAGE)
          end,
        },
        query = vim.treesitter.query.parse('markdown', ''),
      }
    end
    stub.replace(
      mod_registry,
      'list',
      function() return { probe_mod 'probe', probe_mod 'quote' } end
    )
    local quote_config = plugin_session.mod_config 'quote'
    stub.replace(quote_config, 'enabled', false)
    expect.matches(run_health(), MOD_HEALTH_MESSAGE, 'mod section')
    expect.equal(#checked_configs, 1, 'only the enabled mod')
  end)

  spec.it('says whether the mermaid renderer was found', function()
    plugin_session.start {
      renderer = 'plain',
      diagrams = { mermaid = { command = vim.v.progpath } },
    }
    expect.matches(
      run_health(),
      ("mermaid diagram renderer '%s' found"):format(vim.pesc(vim.v.progpath)),
      'renderer found'
    )
    vim.cmd 'tabclose'
    plugin_session.start {
      renderer = 'plain',
      diagrams = { mermaid = { command = MISSING_COMMAND } },
    }
    local report = run_health()
    expect.matches(
      report,
      ("mermaid diagram renderer '%s' not found"):format(
        vim.pesc(MISSING_COMMAND)
      ),
      'renderer missing'
    )
    expect.matches(report, 'mermaid%-cli', 'advice')
    vim.cmd 'tabclose'
    plugin_session.start {
      renderer = 'plain',
      diagrams = { mermaid = { enabled = false } },
    }
    expect.matches(run_health(), 'mermaid diagrams turned off', 'turned off')
  end)
end)
