local expect = require 'harness.assertions'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local mermaid_work_files =
  require 'scaled_markdown.mods.code_block.mermaid_work_files'
local spec = require 'harness.spec'

local MERMAID_CONFIG = '{"theme":"base"}'

---@return string
local function new_folder()
  local folder = vim.fn.tempname()
  vim.fn.mkdir(folder, 'p')
  return folder
end

spec.describe('mermaid_work_files', function()
  spec.it('writes both config files of a run', function()
    local folder = new_folder()
    local files = mermaid_work_files.write_configs({
      command = 'mmdc',
      mermaid_config = MERMAID_CONFIG,
      scale = 2,
    }, folder, 3)
    expect.truthy(files, 'files')
    local run_files = files --[[@as MermaidRunFilesProps]]
    expect.equal(
      run_files.mermaid_config,
      vim.fs.joinpath(folder, 'mermaid-3.json'),
      'mermaid path'
    )
    expect.equal(
      file_reader.read(run_files.mermaid_config),
      MERMAID_CONFIG,
      'mermaid content'
    )
    expect.truthy(
      file_reader.read(run_files.puppeteer_config),
      'puppeteer content'
    )
    expect.equal(run_files.scale, 2, 'scale')
  end)

  spec.it('reports a folder it cannot write to', function()
    local files, message = mermaid_work_files.write_configs({
      command = 'mmdc',
      mermaid_config = MERMAID_CONFIG,
      scale = 2,
    }, vim.fs.joinpath(vim.fn.tempname(), 'missing'), 1)
    expect.is_nil(files, 'files')
    expect.matches(message --[[@as string]], 'cannot write', 'message')
  end)
end)
