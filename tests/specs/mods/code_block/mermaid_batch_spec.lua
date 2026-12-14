local expect = require 'harness.assertions'
local mermaid_batch = require 'scaled_markdown.mods.code_block.mermaid_batch'
local spec = require 'harness.spec'

---@param key string
---@param text string
---@return GenerationJobProps
local function job(key, text)
  return { key = key, text = text, options = {}, path = key .. '.png' }
end

---@param jobs GenerationJobProps[]
---@return string[]
local function keys(jobs)
  return vim.tbl_map(
    ---@param each GenerationJobProps
    ---@return string
    function(each) return each.key end,
    jobs
  )
end

spec.describe('mermaid_batch', function()
  spec.it(
    'puts each diagram in its own fence, in order',
    function()
      expect.equal(
        mermaid_batch.build_markdown {
          job('a', 'flowchart LR\n  A --> B'),
          job('b', 'pie\n  "x" : 1'),
        },
        '```mermaid\nflowchart LR\n  A --> B\n```\n\n```mermaid\npie\n  "x" : 1\n```\n',
        'markdown'
      )
    end
  )

  spec.it('names the pictures after the output and their place', function()
    expect.equal(
      mermaid_batch.output '/work/batch-1',
      '/work/batch-1/diagrams.md',
      'output'
    )
    expect.equal(
      mermaid_batch.picture('/work/batch-1', 3),
      '/work/batch-1/diagrams-3.png',
      'third picture'
    )
  end)

  spec.it('joins two or more diagrams', function()
    local batch_jobs, single_jobs = mermaid_batch.partition {
      job('a', 'graph TD\n  A'),
      job('b', 'graph TD\n  B'),
    }
    expect.deep_equal(keys(batch_jobs), { 'a', 'b' }, 'batch')
    expect.deep_equal(keys(single_jobs), {}, 'single')
  end)

  spec.it('runs a lone diagram by itself', function()
    local batch_jobs, single_jobs =
      mermaid_batch.partition { job('a', 'graph TD\n  A') }
    expect.deep_equal(keys(batch_jobs), {}, 'batch')
    expect.deep_equal(keys(single_jobs), { 'a' }, 'single')
  end)

  spec.it('keeps a diagram that would end its fence early apart', function()
    local batch_jobs, single_jobs = mermaid_batch.partition {
      job('a', 'graph TD\n  A'),
      job('fence', 'graph TD\n  A["```"]\n  B:::'),
      job('b', 'graph TD\n  B'),
    }
    expect.deep_equal(keys(batch_jobs), { 'a', 'b' }, 'batch')
    expect.deep_equal(keys(single_jobs), { 'fence' }, 'single')
  end)

  spec.it(
    'keeps a fence that only mermaid-cli reads as closed apart',
    function()
      ---@type table<string, string>
      local text_by_case = {
        ['no-break space'] = 'graph TD\n  A\n```\194\160\n```mermaid\ngraph TD\n  B',
        ['carriage return'] = 'graph TD\n  A\n```\rB',
        ['line separator'] = 'graph TD\n  A\n```\226\128\168B',
        ['wide space'] = 'graph TD\n  A\n:::\227\128\128',
      }
      for case, text in pairs(text_by_case) do
        local batch_jobs, single_jobs = mermaid_batch.partition {
          job('a', 'graph TD\n  A'),
          job('fence', text),
          job('b', 'graph TD\n  B'),
        }
        expect.deep_equal(keys(batch_jobs), { 'a', 'b' }, case)
        expect.deep_equal(keys(single_jobs), { 'fence' }, case)
      end
    end
  )
end)
