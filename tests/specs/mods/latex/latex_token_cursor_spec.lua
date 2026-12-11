local expect = require 'harness.assertions'
local latex_token_cursor =
  require 'scaled_markdown.mods.latex.latex_token_cursor'
local spec = require 'harness.spec'

local SOURCE_DESCRIPTION_FORMAT = 'source %q'
---@type string[]
local MALFORMED_SOURCES = {
  '',
  '}',
  '\\',
  'a\\',
  '{',
  '[',
  '}{',
  '{[}',
  '[{]',
  '^',
  [[\frac{1]],
  [[\sqrt[3{x}]],
}

---@param source string
---@return LatexTokenCursorProps
local function start(source) return latex_token_cursor.new(source, true) end

---@param cursor LatexTokenCursorProps
---@return string
local function copied(cursor) return table.concat(cursor.output) end

---@param cursor LatexTokenCursorProps
---@return [boolean, boolean?]
local function take_argument(cursor)
  return { latex_token_cursor.take_argument(cursor) }
end

---@param cursor LatexTokenCursorProps
local function copy_everything(cursor)
  for _ = 1, #cursor.tokens + 1 do
    latex_token_cursor.copy_whitespace(cursor)
    latex_token_cursor.copy_star(cursor)
    latex_token_cursor.copy_optional(cursor)
    latex_token_cursor.copy_group(cursor)
  end
end

spec.describe('latex_token_cursor', function()
  spec.it('starts at the first token with nothing copied', function()
    local cursor = start [[\alpha x]]
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'command', value = 'alpha' },
      'first token'
    )
    expect.equal(copied(cursor), '', 'output')
  end)

  spec.it('starts with one frame in the style of the formula', function()
    local display = latex_token_cursor.new('x', true)
    expect.equal(#display.frames, 1, 'frames')
    expect.deep_equal(
      latex_token_cursor.frame(display),
      { is_display = true, is_environment = false },
      'display formula'
    )
    expect.deep_equal(
      latex_token_cursor.frame(latex_token_cursor.new('x', false)),
      { is_display = false, is_environment = false },
      'inline formula'
    )
  end)

  spec.it('reads the token it is on without moving', function()
    local cursor = start [[a\beta]]
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'character', value = 'a' },
      'current token'
    )
    expect.equal(copied(cursor), '', 'output')
  end)

  spec.it('adds emitted text to the output without moving', function()
    local cursor = start 'x'
    latex_token_cursor.emit(cursor, [[\textcolor{red}{]])
    latex_token_cursor.emit(cursor, '}')
    expect.equal(copied(cursor), [[\textcolor{red}{}]], 'output')
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'character', value = 'x' },
      'current token'
    )
  end)

  spec.it('copies a token as it was written and moves past it', function()
    local cursor = start [[\alpha x]]
    expect.equal(latex_token_cursor.copy_token(cursor), [[\alpha]], 'command')
    expect.equal(latex_token_cursor.copy_token(cursor), ' ', 'whitespace')
    expect.equal(latex_token_cursor.copy_token(cursor), 'x', 'character')
    expect.equal(copied(cursor), [[\alpha x]], 'output')
    expect.is_nil(latex_token_cursor.peek(cursor), 'end')
  end)

  spec.it('copies whitespace up to the next token', function()
    local cursor = start ' \t\n x y'
    latex_token_cursor.copy_whitespace(cursor)
    expect.equal(copied(cursor), ' \t\n ', 'whitespace')
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'character', value = 'x' },
      'next token'
    )
    latex_token_cursor.copy_whitespace(cursor)
    expect.equal(copied(cursor), ' \t\n ', 'nothing before a token')
  end)

  spec.it('copies a group with the groups nested inside it', function()
    local cursor = start '{a{b}{c{d}}}e'
    expect.equal(
      latex_token_cursor.copy_group(cursor),
      'a{b}{c{d}}',
      'text of the group'
    )
    expect.equal(copied(cursor), '{a{b}{c{d}}}', 'output')
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'character', value = 'e' },
      'next token'
    )
  end)

  spec.it('copies one token for an argument without braces', function()
    local cursor = start [[\alpha2]]
    expect.equal(latex_token_cursor.copy_group(cursor), [[\alpha]], 'argument')
    expect.equal(copied(cursor), [[\alpha]], 'output')
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'character', value = '2' },
      'next token'
    )
  end)

  spec.it('copies nothing for a group that is missing', function()
    local cursor = start 'x'
    latex_token_cursor.copy_token(cursor)
    expect.equal(latex_token_cursor.copy_group(cursor), '', 'text of the group')
    expect.equal(copied(cursor), 'x', 'output')
  end)

  spec.it('copies a group that never closes up to the end', function()
    local cursor = start '{a{b}'
    expect.equal(
      latex_token_cursor.copy_group(cursor),
      'a{b}',
      'text of the group'
    )
    expect.equal(copied(cursor), '{a{b}', 'output')
    expect.is_nil(latex_token_cursor.peek(cursor), 'end')
  end)

  spec.it('copies a star and nothing else', function()
    local starred = start '*x'
    latex_token_cursor.copy_star(starred)
    expect.equal(copied(starred), '*', 'star')
    expect.deep_equal(
      latex_token_cursor.peek(starred),
      { kind = 'character', value = 'x' },
      'token after the star'
    )
    for _, source in ipairs { 'x*', [[\*]], '' } do
      local cursor = start(source)
      latex_token_cursor.copy_star(cursor)
      expect.equal(copied(cursor), '', SOURCE_DESCRIPTION_FORMAT:format(source))
    end
  end)

  spec.it('copies an optional argument with its brackets', function()
    local cursor = start '[3]{x}'
    latex_token_cursor.copy_optional(cursor)
    expect.equal(copied(cursor), '[3]', 'output')
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'group_open', value = '{' },
      'next token'
    )
  end)

  spec.it('copies nothing where no optional argument opens', function()
    for _, source in ipairs { 'x[3]', '{[3]}', ']', '' } do
      local cursor = start(source)
      latex_token_cursor.copy_optional(cursor)
      expect.equal(copied(cursor), '', SOURCE_DESCRIPTION_FORMAT:format(source))
    end
  end)

  spec.it('keeps a bracket inside braces in the optional argument', function()
    local cursor = start '[{a]{b]}}c]d'
    latex_token_cursor.copy_optional(cursor)
    expect.equal(copied(cursor), '[{a]{b]}}c]', 'output')
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'character', value = 'd' },
      'next token'
    )
  end)

  spec.it(
    'copies an optional argument that never closes up to the end',
    function()
      local cursor = start '[a{b]'
      expect.succeeds(
        function() latex_token_cursor.copy_optional(cursor) end,
        'unclosed bracket'
      )
      expect.equal(copied(cursor), '[a{b]', 'output')
      expect.is_nil(latex_token_cursor.peek(cursor), 'end')
    end
  )

  spec.it('takes no argument where none is expected', function()
    local cursor = start 'x'
    expect.deep_equal(take_argument(cursor), { false }, 'argument')
  end)

  spec.it('hands each argument its style in the order they come', function()
    local cursor = start 'x'
    latex_token_cursor.expect_arguments(cursor, 3, { true, false })
    expect.deep_equal(take_argument(cursor), { true, true }, 'first')
    expect.deep_equal(take_argument(cursor), { true, false }, 'second')
    expect.deep_equal(take_argument(cursor), { true }, 'third, without a style')
    expect.deep_equal(take_argument(cursor), { false }, 'after the last')
  end)

  spec.it('hands out arguments without a style when none is given', function()
    local cursor = start 'x'
    latex_token_cursor.expect_arguments(cursor, 1)
    expect.deep_equal(take_argument(cursor), { true }, 'only argument')
    expect.deep_equal(take_argument(cursor), { false }, 'after the last')
  end)

  spec.it('starts over when arguments are expected again', function()
    local cursor = start 'x'
    latex_token_cursor.expect_arguments(cursor, 2, { true, true })
    take_argument(cursor)
    latex_token_cursor.expect_arguments(cursor, 1, { false })
    expect.deep_equal(take_argument(cursor), { true, false }, 'first')
    expect.deep_equal(take_argument(cursor), { false }, 'after the last')
  end)

  spec.it('keeps the arguments a frame expects to that frame', function()
    local cursor = start 'x'
    latex_token_cursor.expect_arguments(cursor, 1, { true })
    latex_token_cursor.push_frame(cursor, false, false)
    expect.deep_equal(take_argument(cursor), { false }, 'inner frame')
    latex_token_cursor.pop_frame(cursor, false)
    expect.deep_equal(take_argument(cursor), { true, true }, 'outer frame')
  end)

  spec.it('makes a pushed frame the current one', function()
    local cursor = start 'x'
    latex_token_cursor.push_frame(cursor, false, true)
    expect.equal(#cursor.frames, 2, 'frames')
    expect.deep_equal(
      latex_token_cursor.frame(cursor),
      { is_display = false, is_environment = true },
      'current frame'
    )
  end)

  spec.it('pops an environment frame only as an environment', function()
    local cursor = start 'x'
    latex_token_cursor.push_frame(cursor, false, true)
    latex_token_cursor.pop_frame(cursor, false)
    expect.equal(#cursor.frames, 2, 'after a closing brace')
    latex_token_cursor.pop_frame(cursor, true)
    expect.equal(#cursor.frames, 1, 'after the end of the environment')
    expect.equal(latex_token_cursor.frame(cursor).is_display, true, 'style')
  end)

  spec.it('pops a group frame only as a group', function()
    local cursor = start 'x'
    latex_token_cursor.push_frame(cursor, false, false)
    latex_token_cursor.pop_frame(cursor, true)
    expect.equal(#cursor.frames, 2, 'after the end of an environment')
    latex_token_cursor.pop_frame(cursor, false)
    expect.equal(#cursor.frames, 1, 'after a closing brace')
  end)

  spec.it('keeps the outermost frame', function()
    local cursor = start '}'
    latex_token_cursor.pop_frame(cursor, false)
    latex_token_cursor.pop_frame(cursor, true)
    expect.deep_equal(
      cursor.frames,
      { { is_display = true, is_environment = false } },
      'frames'
    )
  end)

  spec.it('finds the next token that is not whitespace', function()
    local cursor = start ' \n ^2'
    expect.deep_equal(
      latex_token_cursor.next_significant(cursor),
      { kind = 'superscript', value = '^' },
      'after whitespace'
    )
    expect.deep_equal(
      latex_token_cursor.peek(cursor),
      { kind = 'whitespace', value = ' \n ' },
      'cursor has not moved'
    )
    latex_token_cursor.copy_whitespace(cursor)
    expect.deep_equal(
      latex_token_cursor.next_significant(cursor),
      { kind = 'superscript', value = '^' },
      'current token'
    )
  end)

  spec.it('finds no next token in trailing whitespace', function()
    expect.is_nil(latex_token_cursor.next_significant(start '  '), 'spaces')
    expect.is_nil(latex_token_cursor.next_significant(start ''), 'empty')
  end)

  spec.it('copies malformed input to its end without an error', function()
    for _, source in ipairs(MALFORMED_SOURCES) do
      local description = SOURCE_DESCRIPTION_FORMAT:format(source)
      local cursor = start(source)
      expect.succeeds(function() copy_everything(cursor) end, description)
      expect.equal(copied(cursor), source, description)
      expect.is_nil(latex_token_cursor.peek(cursor), description)
    end
  end)
end)
