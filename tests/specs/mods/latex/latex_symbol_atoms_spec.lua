local LATEX_SYMBOL_ATOMS =
  require 'scaled_markdown.mods.latex.latex_symbol_atoms'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

spec.describe('latex_symbol_atoms', function()
  spec.it('gives commands the spacing class TeX gives them', function()
    local atoms = LATEX_SYMBOL_ATOMS.BY_COMMAND
    expect.equal(atoms.alpha.kind, 'ordinary', 'greek letter')
    expect.equal(atoms.times.kind, 'binary', 'operator')
    expect.equal(atoms.leq.kind, 'relation', 'relation')
    expect.equal(atoms.to.kind, 'relation', 'arrow')
    expect.equal(atoms.langle.kind, 'opening', 'opening delimiter')
    expect.equal(atoms.rangle.kind, 'closing', 'closing delimiter')
    expect.equal(atoms.partial.kind, 'ordinary', 'partial')
  end)

  spec.it('knows which operators take limits', function()
    local atoms = LATEX_SYMBOL_ATOMS.BY_COMMAND
    expect.equal(atoms.sum.kind, 'operator', 'sum')
    expect.equal(atoms.sum.has_limits, true, 'sum limits')
    expect.equal(atoms.int.kind, 'operator', 'integral')
    expect.falsy(atoms.int.has_limits, 'integral limits')
    expect.equal(atoms.lim.has_limits, true, 'lim limits')
    expect.equal(atoms.sin.is_named_operator, true, 'named operator')
  end)

  spec.it('colors symbols in the class the text renderer uses', function()
    expect.equal(
      LATEX_SYMBOL_ATOMS.BY_COMMAND.sum.symbol_class,
      'large_operator',
      'sum'
    )
    expect.equal(
      LATEX_SYMBOL_ATOMS.BY_COMMAND.sin.symbol_class,
      'function',
      'sin'
    )
    expect.equal(
      LATEX_SYMBOL_ATOMS.BY_CHARACTER['7'].symbol_class,
      'number',
      'digit'
    )
    expect.equal(
      LATEX_SYMBOL_ATOMS.BY_CHARACTER['='].symbol_class,
      'relation',
      'equals'
    )
  end)

  spec.it('leaves out commands whose layout depends on what follows', function()
    expect.is_nil(LATEX_SYMBOL_ATOMS.BY_COMMAND.dots, 'dots')
    expect.is_nil(LATEX_SYMBOL_ATOMS.BY_COMMAND.bmod, 'bmod')
  end)
end)
