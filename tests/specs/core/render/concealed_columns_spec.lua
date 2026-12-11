local buffer_factory = require 'helpers.buffer_factory'
local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local LINE = 'a **bold** `c` x'
local TARGET_COL = #LINE - 1
local NAMESPACE = vim.api.nvim_create_namespace 'concealed_columns_spec'
local ESCAPED_LINE = [[a\_b \# x]]
local INLINE_LANGUAGE = 'markdown_inline'
local ESCAPE_QUERY =
  '((backslash_escape) @conceal (#offset! @conceal 0 0 0 -1) (#set! conceal ""))'

---@param start_col integer
---@param end_col integer
---@param replacement string
local function conceal(start_col, end_col, replacement)
  vim.api.nvim_buf_set_extmark(0, NAMESPACE, 0, start_col, {
    end_row = 0,
    end_col = end_col,
    conceal = replacement,
  })
end

---@param is_counted? fun(col: integer): boolean
---@return integer
local function count(is_counted)
  return concealed_columns.count_before(0, 0, TARGET_COL, is_counted)
end

spec.describe('concealed_columns', function()
  spec.before_each(function()
    local buf = buffer_factory.from_lines { LINE }
    vim.treesitter.stop(buf)
    vim.wo.conceallevel = 2
  end)

  spec.it(
    'counts nothing on a plain line',
    function() expect.equal(count(), 0, 'columns') end
  )

  spec.it('counts hidden text once', function()
    conceal(2, 4, '')
    conceal(2, 3, '')
    conceal(8, 10, '')
    expect.equal(count(), 4, 'columns')
  end)

  spec.it('keeps the column of a replacement', function()
    conceal(11, 12, ' ')
    conceal(13, 14, ' ')
    expect.equal(count(), 0, 'shown replacements')
    vim.wo.conceallevel = 3
    expect.equal(count(), 2, 'hidden replacements')
  end)

  spec.it('counts nothing after the column', function()
    conceal(TARGET_COL, #LINE, '')
    expect.equal(count(), 0, 'columns')
  end)

  spec.it('counts nothing while hidden text is shown', function()
    conceal(2, 4, '')
    vim.wo.conceallevel = 0
    expect.equal(count(), 0, 'columns')
  end)

  spec.it('leaves out text and replacements that do not count', function()
    conceal(2, 4, '')
    conceal(11, 12, ' ')
    local function is_counted(col) return col < 4 end
    expect.equal(count(is_counted), 2, 'columns')
  end)

  spec.it('counts what the highlighter hides', function()
    vim.treesitter.start(0, 'markdown')
    vim.treesitter.get_parser(0, 'markdown'):parse(true)
    expect.equal(count(), 6, 'emphasis and code delimiters')
  end)

  spec.it('counts the part of a node that a query hides', function()
    local escape_query =
      vim.treesitter.query.parse(INLINE_LANGUAGE, ESCAPE_QUERY)
    local read_query = vim.treesitter.query.get
    stub.replace(
      vim.treesitter.query,
      'get',
      ---@param language string
      ---@param name string
      ---@return vim.treesitter.Query?
      function(language, name)
        if language == INLINE_LANGUAGE then return escape_query end
        return read_query(language, name)
      end
    )
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { ESCAPED_LINE })
    vim.treesitter.start(0, 'markdown')
    vim.treesitter.get_parser(0, 'markdown'):parse(true)
    expect.equal(
      concealed_columns.count_before(0, 0, #ESCAPED_LINE - 1),
      2,
      'one backslash for each escape'
    )
  end)

  spec.it('reads a row once for every picture on it', function()
    conceal(2, 4, '')
    conceal(8, 10, '')
    local reads = stub.spy(vim.api, 'nvim_buf_get_extmarks')
    local count_hidden = concealed_columns.counter(0)
    expect.equal(count_hidden(0, 6), 2, 'first picture')
    expect.equal(count_hidden(0, TARGET_COL), 4, 'second picture')
    expect.equal(#reads, 1, 'reads of the row')
  end)
end)
