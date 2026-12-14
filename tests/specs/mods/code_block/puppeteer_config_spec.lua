local expect = require 'harness.assertions'
local puppeteer_config =
  require 'scaled_markdown.mods.code_block.puppeteer_config'
local spec = require 'harness.spec'

local BLOCK = puppeteer_config.NETWORK_BLOCK_ARGUMENT

---@param content string
---@return string
local function write_user_config(content)
  local path = vim.fn.tempname() .. '.json'
  local file = assert(io.open(path, 'wb'))
  file:write(content)
  file:close()
  return path
end

---@param user_path? string
---@return table<string, any>
local function decode(user_path)
  local encoded, message = puppeteer_config.encode(user_path)
  expect.is_nil(message, 'message')
  return vim.json.decode(encoded --[[@as string]])
end

spec.describe('puppeteer_config', function()
  spec.it(
    'blocks the network when the user sets nothing',
    function() expect.deep_equal(decode(nil), { args = { BLOCK } }, 'config') end
  )

  spec.it('keeps the user settings and arguments', function()
    local config = decode(write_user_config [[
      {
        "executablePath": "/usr/bin/google-chrome",
        "args": ["--no-sandbox", "--disable-gpu"],
        "defaultViewport": {}
      }
    ]])
    expect.equal(
      config.executablePath,
      '/usr/bin/google-chrome',
      'executable path'
    )
    expect.deep_equal(
      config.args,
      { '--no-sandbox', '--disable-gpu', BLOCK },
      'arguments'
    )
    expect.equal(
      vim.json.encode(config.defaultViewport),
      '{}',
      'empty object stays an object'
    )
  end)

  spec.it('adds the block to a user config without arguments', function()
    local config = decode(write_user_config '{ "headless": "shell" }')
    expect.deep_equal(
      config,
      { headless = 'shell', args = { BLOCK } },
      'config'
    )
  end)

  spec.it('reports a user config it cannot use', function()
    ---@type [string?, string][]
    local cases = {
      { nil, 'cannot read puppeteer_config' },
      { 'not json', 'cannot parse puppeteer_config' },
      { '["--no-sandbox"]', 'holds no JSON object' },
    }
    for _, case in ipairs(cases) do
      local path = case[1] and write_user_config(case[1])
        or vim.fn.tempname() .. '.missing.json'
      local encoded, message = puppeteer_config.encode(path)
      expect.is_nil(encoded, case[2])
      expect.matches(message --[[@as string]], case[2], case[2])
    end
  end)
end)
