local SYMBOL_CELL_GEOMETRY =
  require 'scaled_markdown.core.symbolize.symbol_cell_geometry'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local symbol_atom_partition =
  require 'scaled_markdown.core.symbolize.symbol_atom_partition'
local symbol_catalog = require 'scaled_markdown.core.symbolize.symbol_catalog'
local symbol_cell_matcher =
  require 'scaled_markdown.core.symbolize.symbol_cell_matcher'

local RANDOM_SEED = 1
local RANDOM_CELLS = 300
local COVERAGE_STEPS = 8
local OCTANT_ATOM_COUNT = 8
---@type string[]
local SPECIFICATIONS = {
  'octant+solid+half+quad',
  'octant+solid+half+quad+eighth',
  'wedge+octant+solid',
  'braille',
  'sextant+solid',
}

---@return number[]
local function build_random_coverages()
  ---@type number[]
  local coverages = {}
  for index = 1, SYMBOL_CELL_GEOMETRY.SUBCELL_COUNT do
    coverages[index] = math.random(0, COVERAGE_STEPS) / COVERAGE_STEPS
  end
  return coverages
end

---@param coverages number[]
---@param candidates SymbolCandidateProps[]
---@return string
local function match_by_brute_force(coverages, candidates)
  local best_character = candidates[1].character
  local best_cost = math.huge
  for _, candidate in ipairs(candidates) do
    local cost = #candidate.filled_subcells
    for _, subcell_index in ipairs(candidate.filled_subcells) do
      cost = cost - 2 * coverages[subcell_index]
    end
    if cost < best_cost then
      best_cost = cost
      best_character = candidate.character
    end
  end
  return best_character
end

spec.describe('symbol_atom_partition', function()
  spec.it('matches the brute force choice for every symbol set', function()
    math.randomseed(RANDOM_SEED)
    for _, specification in ipairs(SPECIFICATIONS) do
      local candidates = symbol_catalog.resolve(specification)
      for _ = 1, RANDOM_CELLS do
        local coverages = build_random_coverages()
        expect.equal(
          symbol_cell_matcher.match(coverages, candidates),
          match_by_brute_force(coverages, candidates),
          specification
        )
      end
    end
  end)

  spec.it('splits octants into their eight blocks', function()
    local partition =
      symbol_atom_partition.resolve(symbol_catalog.resolve 'octant')
    expect.equal(partition.atom_count, OCTANT_ATOM_COUNT, 'atoms')
  end)

  spec.it('covers exactly the filled subcells of each candidate', function()
    local candidates = symbol_catalog.resolve 'wedge+octant+solid'
    local partition = symbol_atom_partition.resolve(candidates)
    for candidate_index, candidate in ipairs(candidates) do
      ---@type table<integer, boolean>
      local is_candidate_atom = {}
      for _, atom in ipairs(partition.atoms_by_candidate[candidate_index]) do
        is_candidate_atom[atom] = true
      end
      ---@type table<integer, boolean>
      local is_filled = {}
      for _, subcell_index in ipairs(candidate.filled_subcells) do
        is_filled[subcell_index] = true
      end
      for subcell_index = 1, SYMBOL_CELL_GEOMETRY.SUBCELL_COUNT do
        local atom = partition.atom_by_subcell[subcell_index]
        expect.equal(
          atom ~= nil and is_candidate_atom[atom] == true,
          is_filled[subcell_index] == true,
          candidate.character
        )
      end
    end
  end)

  spec.it('reuses the partition of the same candidate list', function()
    local candidates = symbol_catalog.resolve 'braille'
    expect.equal(
      symbol_atom_partition.resolve(candidates),
      symbol_atom_partition.resolve(candidates),
      'cached'
    )
  end)
end)
