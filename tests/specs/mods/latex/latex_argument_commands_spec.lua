local LATEX_ARGUMENT_COMMANDS =
  require 'scaled_markdown.mods.latex.latex_argument_commands'
local expect = require 'harness.assertions'
local latex_tokenizer = require 'scaled_markdown.mods.latex.latex_tokenizer'
local spec = require 'harness.spec'

local COMMAND_PREFIX = '\\'
local END_COMMAND = 'end'
---@type table<string, table<string, any>>
local COMMANDS_BY_READING = {
  ['colored arguments'] = LATEX_ARGUMENT_COMMANDS.ARGUMENT_COUNTS,
  ['raw groups'] = LATEX_ARGUMENT_COMMANDS.RAW_GROUP_COUNTS,
  ['a raw next token'] = LATEX_ARGUMENT_COMMANDS.RAW_NEXT_TOKEN,
  ['a style switch'] = LATEX_ARGUMENT_COMMANDS.STYLE_SWITCHES,
}
---@type table<string, integer>[]
local COUNT_TABLES = {
  LATEX_ARGUMENT_COMMANDS.ARGUMENT_COUNTS,
  LATEX_ARGUMENT_COMMANDS.RAW_GROUP_COUNTS,
}
---@type table<string, boolean>[]
local FLAG_TABLES = {
  LATEX_ARGUMENT_COMMANDS.RAW_NEXT_TOKEN,
  LATEX_ARGUMENT_COMMANDS.DISPLAY_ENVIRONMENTS,
  LATEX_ARGUMENT_COMMANDS.ENVIRONMENTS_WITH_SPECIFICATION,
}

spec.describe('latex_argument_commands', function()
  spec.it('counts the arguments of every command that styles them', function()
    for command in pairs(LATEX_ARGUMENT_COMMANDS.ARGUMENT_STYLES) do
      expect.truthy(LATEX_ARGUMENT_COMMANDS.ARGUMENT_COUNTS[command], command)
    end
  end)

  spec.it('styles only arguments that a command takes', function()
    for command, styles in pairs(LATEX_ARGUMENT_COMMANDS.ARGUMENT_STYLES) do
      local argument_count = LATEX_ARGUMENT_COMMANDS.ARGUMENT_COUNTS[command]
      for argument_index, style in pairs(styles) do
        expect.at_least(argument_index, 1, command)
        expect.at_least(argument_count, argument_index, command)
        expect.equal(type(style), 'boolean', command)
      end
    end
  end)

  spec.it('counts arguments in positive whole numbers', function()
    for _, counts in ipairs(COUNT_TABLES) do
      for command, count in pairs(counts) do
        expect.equal(type(count), 'number', command)
        expect.at_least(count, 1, command)
        expect.equal(count, math.floor(count), command)
      end
    end
  end)

  spec.it('reads what follows a command in one way only', function()
    ---@type table<string, string>
    local reading_by_command = {}
    for reading, commands in pairs(COMMANDS_BY_READING) do
      for command in pairs(commands) do
        expect.is_nil(
          reading_by_command[command],
          ('%s read as %s'):format(command, reading)
        )
        reading_by_command[command] = reading
      end
    end
  end)

  spec.it(
    'reads the name of an environment that ends as a raw group',
    function()
      expect.equal(
        LATEX_ARGUMENT_COMMANDS.RAW_GROUP_COUNTS[END_COMMAND],
        1,
        'raw groups'
      )
    end
  )

  spec.it('names every command the way the tokenizer reads it', function()
    for _, commands in pairs(COMMANDS_BY_READING) do
      for command in pairs(commands) do
        expect.deep_equal(
          latex_tokenizer.tokenize(COMMAND_PREFIX .. command),
          { { kind = 'command', value = command } },
          command
        )
      end
    end
  end)

  spec.it('switches style to display or away from it', function()
    for command, is_display in pairs(LATEX_ARGUMENT_COMMANDS.STYLE_SWITCHES) do
      expect.equal(type(is_display), 'boolean', command)
    end
  end)

  spec.it('lists no command or environment as switched off', function()
    for _, flags in ipairs(FLAG_TABLES) do
      for name, is_listed in pairs(flags) do
        expect.equal(is_listed, true, name)
      end
    end
  end)
end)
