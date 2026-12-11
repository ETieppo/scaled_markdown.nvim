local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local render_diagnostics =
  require 'scaled_markdown.core.render.render_diagnostics'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@param buf integer
---@return vim.Diagnostic[]
local function shown(buf)
  return vim.diagnostic.get(
    buf,
    { namespace = render_diagnostics.namespace_id() }
  )
end

spec.describe('render_diagnostics', function()
  spec.it('shows what a render collected', function()
    local buf = buffer_factory.from_lines { 'a', '$$\\frac{$$' }
    render_diagnostics.begin_render(buf)
    render_diagnostics.add(buf, 1, 0, 'Unexpected end of input')
    render_diagnostics.commit(buf)
    local diagnostics = shown(buf)
    expect.equal(#diagnostics, 1, 'count')
    expect.equal(diagnostics[1].lnum, 1, 'row')
    expect.equal(diagnostics[1].message, 'Unexpected end of input', 'message')
    expect.equal(
      diagnostics[1].severity,
      vim.diagnostic.severity.ERROR,
      'severity'
    )
    expect.equal(diagnostics[1].source, 'scaled_markdown', 'source')
  end)

  spec.it('drops what the next render no longer reports', function()
    local buf = buffer_factory.from_lines { '$$x$$' }
    render_diagnostics.begin_render(buf)
    render_diagnostics.add(buf, 0, 0, 'broken')
    render_diagnostics.commit(buf)
    render_diagnostics.begin_render(buf)
    render_diagnostics.commit(buf)
    expect.equal(#shown(buf), 0, 'count')
  end)

  spec.it('sets nothing again while the list is the same', function()
    local buf = buffer_factory.from_lines { '$$x$$' }
    local calls = stub.spy(vim.diagnostic, 'set')
    for _ = 1, 3 do
      render_diagnostics.begin_render(buf)
      render_diagnostics.add(buf, 0, 0, 'broken')
      render_diagnostics.commit(buf)
    end
    expect.equal(#calls, 1, 'calls')
  end)

  spec.it('clears a buffer', function()
    local buf = buffer_factory.from_lines { '$$x$$' }
    render_diagnostics.begin_render(buf)
    render_diagnostics.add(buf, 0, 0, 'broken')
    render_diagnostics.commit(buf)
    render_diagnostics.clear(buf)
    expect.equal(#shown(buf), 0, 'count')
  end)
end)
