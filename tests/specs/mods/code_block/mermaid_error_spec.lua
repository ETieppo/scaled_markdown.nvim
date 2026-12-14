local expect = require 'harness.assertions'
local mermaid_error = require 'scaled_markdown.mods.code_block.mermaid_error'
local spec = require 'harness.spec'

local PARSE_ERROR_STDERR = table.concat({
  '',
  'Error: Parse error on line 2:',
  '...lowchart LR  A --> --> ((( broken',
  '----------------------^',
  "Expecting 'AMP', 'COLON', ..., got 'LINK'",
  'Parser.parseError (https://mermaid-cli-intercept.invalid/mermaid.js:1:2)',
  '    at async renderMermaid (file:///usr/lib/mmdc/index.js:9:9)',
  '',
}, '\n')
local PARSE_ERROR_MESSAGE = table.concat({
  'Error: Parse error on line 2:',
  '...lowchart LR  A --> --> ((( broken',
  '----------------------^',
  "Expecting 'AMP', 'COLON', ..., got 'LINK'",
}, '\n')
local TIMEOUT_MS = 60000

---@param code integer
---@param stderr? string
---@return vim.SystemCompleted
local function result(code, stderr)
  return { code = code, signal = 0, stderr = stderr }
end

spec.describe('mermaid_error', function()
  spec.it(
    'keeps the lines from Error: up to the stack',
    function()
      expect.equal(
        mermaid_error.extract(PARSE_ERROR_STDERR),
        PARSE_ERROR_MESSAGE,
        'message'
      )
    end
  )

  spec.it('stops at a stack line that starts with at', function()
    local stderr = 'Error: Lexical error\n    at Object.parse (x.js:1:1)\n'
    expect.equal(
      mermaid_error.extract(stderr),
      'Error: Lexical error',
      'message'
    )
  end)

  spec.it(
    'drops terminal colors',
    function()
      expect.equal(
        mermaid_error.extract '\27[31m\nError: No diagram type detected\27[39m',
        'Error: No diagram type detected',
        'message'
      )
    end
  )

  spec.it('finds nothing without an Error: line', function()
    expect.is_nil(
      mermaid_error.extract 'Generating single mermaid chart',
      'log'
    )
    expect.is_nil(mermaid_error.extract(nil), 'no stderr')
  end)

  spec.it(
    'describes a failed run by its error',
    function()
      expect.equal(
        mermaid_error.describe(
          'mmdc',
          result(1, PARSE_ERROR_STDERR),
          TIMEOUT_MS
        ),
        PARSE_ERROR_MESSAGE,
        'parse error'
      )
    end
  )

  spec.it('describes a run without an error by its last line', function()
    expect.equal(
      mermaid_error.describe(
        'mmdc',
        result(1, '\nConfiguration file "x.json" does not exist\n\n'),
        TIMEOUT_MS
      ),
      'Configuration file "x.json" does not exist',
      'last line'
    )
    expect.equal(
      mermaid_error.describe('mmdc', result(3, ''), TIMEOUT_MS),
      'mmdc exited with code 3',
      'silent'
    )
  end)

  spec.it(
    'describes a run that timed out',
    function()
      expect.equal(
        mermaid_error.describe('mmdc', result(124, PARSE_ERROR_STDERR), 60000),
        'mmdc took longer than 60 s and was stopped',
        'timeout'
      )
    end
  )

  spec.it('reads an error of any kind', function()
    local stderr = table.concat({
      '',
      'UnknownDiagramError: No diagram type detected matching given configuration for text: grph TD',
      '    at detectType (https://mermaid-cli-intercept.invalid/mermaid.js:1:2)',
      '    at async renderMermaid (file:///usr/lib/mmdc/index.js:690:22)',
      '',
    }, '\n')
    expect.equal(
      mermaid_error.describe('mmdc', result(1, stderr), TIMEOUT_MS),
      'UnknownDiagramError: No diagram type detected matching given configuration for text: grph TD',
      'message'
    )
  end)

  spec.it('never describes a run by a line of its stack', function()
    local stderr = table.concat({
      'Something went wrong',
      '    at async renderMermaid (file:///usr/lib/mmdc/index.js:690:22)',
      '',
    }, '\n')
    expect.equal(
      mermaid_error.describe('mmdc', result(1, stderr), TIMEOUT_MS),
      'Something went wrong',
      'message'
    )
  end)
end)
