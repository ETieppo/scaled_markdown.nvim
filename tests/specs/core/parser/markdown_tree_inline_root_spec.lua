local expect = require 'harness.assertions'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

spec.describe('markdown_tree inline root', function()
  spec.it('parses a text read several times in a row once', function()
    local parses = stub.spy(vim.treesitter, 'get_string_parser')
    local first_root = markdown_tree.inline_root '**a**'
    expect.equal(markdown_tree.inline_root '**a**', first_root, 'same root')
    expect.equal(#parses, 1, 'parses')
  end)

  spec.it('parses again when the text changes', function()
    local parses = stub.spy(vim.treesitter, 'get_string_parser')
    markdown_tree.inline_root 'a'
    local root = markdown_tree.inline_root '**bc**'
    expect.equal(#parses, 2, 'parses')
    expect.equal(select(4, root:range()), 6, 'root of the new text')
  end)
end)
