local expect = require 'harness.assertions'
local mermaid_command =
  require 'scaled_markdown.mods.code_block.mermaid_command'
local spec = require 'harness.spec'

---@type MermaidRunFilesProps
local FILES = {
  command = '/usr/bin/mmdc',
  mermaid_config = '/work/mermaid-1.json',
  puppeteer_config = '/work/puppeteer-1.json',
  scale = 2,
}

spec.describe('mermaid_command', function()
  spec.it(
    'draws one diagram on a transparent background',
    function()
      expect.deep_equal(
        mermaid_command.build_single(FILES, '/work/0001.mmd', '/work/0001.png'),
        {
          '/usr/bin/mmdc',
          '-p',
          '/work/puppeteer-1.json',
          '-c',
          '/work/mermaid-1.json',
          '-i',
          '/work/0001.mmd',
          '-o',
          '/work/0001.png',
          '-b',
          'transparent',
          '-s',
          '2',
          '-q',
        },
        'command'
      )
    end
  )

  spec.it('draws the fences of a markdown file as PNG', function()
    local command =
      mermaid_command.build_batch(FILES, '/work/batch-1.md', '/out/diagrams.md')
    expect.deep_equal(
      { unpack(command, #command - 1) },
      { '-e', 'png' },
      'format'
    )
    expect.equal(command[7], '/work/batch-1.md', 'input')
    expect.equal(command[9], '/out/diagrams.md', 'output')
  end)
end)
