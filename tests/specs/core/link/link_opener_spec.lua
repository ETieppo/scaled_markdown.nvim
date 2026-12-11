local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local link_opener = require 'scaled_markdown.core.link.link_opener'
local plugin_notifier =
  require 'scaled_markdown.core.notification.plugin_notifier'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@return string[]
local function record_system_opens()
  ---@type string[]
  local opened = {}
  stub.replace(vim.ui, 'open', function(location)
    opened[#opened + 1] = location
    return {}, nil
  end)
  return opened
end

---@param path string
---@param content string
local function write_file(path, content)
  local file = assert(io.open(path, 'wb'))
  file:write(content)
  file:close()
end

---@return string
local function make_folder()
  local folder = vim.fn.tempname()
  vim.fn.mkdir(folder, 'p')
  return assert(vim.uv.fs_realpath(folder))
end

spec.describe('link_opener', function()
  spec.it('opens web addresses with the system handler', function()
    local opened = record_system_opens()
    local buf = buffer_factory.from_lines { 'x' }
    link_opener.follow(buf, 'https://neovim.io')
    expect.deep_equal(opened, { 'https://neovim.io' }, 'opened')
  end)

  spec.it('jumps to a heading and remembers where it came from', function()
    local buf = buffer_factory.from_lines { 'top', '', '## Setup Guide', 'x' }
    link_opener.follow(buf, '#setup-guide')
    expect.equal(vim.api.nvim_win_get_cursor(0)[1], 3, 'on the heading')
    vim.cmd.normal { vim.keycode '<C-o>', bang = true }
    expect.equal(vim.api.nvim_win_get_cursor(0)[1], 1, 'back')
  end)

  spec.it('warns about a missing heading', function()
    ---@type string[]
    local messages = {}
    stub.replace(
      plugin_notifier,
      'notify',
      function(message) messages[#messages + 1] = message end
    )
    local buf = buffer_factory.from_lines { '# Title' }
    link_opener.follow(buf, '#nowhere')
    expect.deep_equal(messages, { 'No heading for #nowhere' }, 'warning')
  end)

  spec.it('opens a text file and jumps to its heading', function()
    local folder = make_folder()
    write_file(folder .. '/other.md', '# Other\n\ntext\n\n## Usage\n')
    local buf = buffer_factory.from_lines { 'x' }
    vim.api.nvim_buf_set_name(buf, folder .. '/README.md')
    link_opener.follow(buf, 'other.md#usage')
    expect.equal(
      vim.api.nvim_buf_get_name(0),
      vim.fs.normalize(folder .. '/other.md'),
      'opened in Neovim'
    )
    expect.equal(vim.api.nvim_win_get_cursor(0)[1], 5, 'on the heading')
  end)

  spec.it('hands binary files to the system viewer', function()
    local opened = record_system_opens()
    local folder = make_folder()
    write_file(folder .. '/cat.png', '\137PNG\r\n\26\n\0\0\0')
    local buf = buffer_factory.from_lines { 'x' }
    vim.api.nvim_buf_set_name(buf, folder .. '/README.md')
    link_opener.follow(buf, 'cat.png')
    expect.deep_equal(
      opened,
      { vim.fs.normalize(folder .. '/cat.png') },
      'viewer'
    )
    expect.equal(vim.api.nvim_get_current_buf(), buf, 'stayed in the document')
  end)
end)
