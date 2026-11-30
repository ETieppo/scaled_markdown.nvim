local SYMBOL_CELL_GEOMETRY =
  require 'scaled_markdown.core.symbolize.symbol_cell_geometry'
local symbol_atom_partition =
  require 'scaled_markdown.core.symbolize.symbol_atom_partition'

local COST_TIE_TOLERANCE = 1e-9

---@class symbol_cell_matcher
local symbol_cell_matcher = {}

---@type number[]
local atom_coverages = {}

---@param subcell_coverages number[]
---@return boolean
local function is_empty(subcell_coverages)
  for subcell_index = 1, SYMBOL_CELL_GEOMETRY.SUBCELL_COUNT do
    if subcell_coverages[subcell_index] > 0 then return false end
  end
  return true
end

---@param subcell_coverages number[]
---@param partition SymbolAtomPartitionProps
local function sum_atom_coverages(subcell_coverages, partition)
  for atom = 1, partition.atom_count do
    atom_coverages[atom] = 0
  end
  local atom_by_subcell = partition.atom_by_subcell
  for subcell_index = 1, SYMBOL_CELL_GEOMETRY.SUBCELL_COUNT do
    local atom = atom_by_subcell[subcell_index]
    if atom then
      atom_coverages[atom] = atom_coverages[atom]
        + subcell_coverages[subcell_index]
    end
  end
end

---@param subcell_coverages number[]
---@param candidates SymbolCandidateProps[]
---@return string
function symbol_cell_matcher.match(subcell_coverages, candidates)
  if is_empty(subcell_coverages) then return candidates[1].character end
  local partition = symbol_atom_partition.resolve(candidates)
  sum_atom_coverages(subcell_coverages, partition)
  local atoms_by_candidate = partition.atoms_by_candidate
  local best_character = candidates[1].character
  local best_cost = math.huge
  for candidate_index, candidate in ipairs(candidates) do
    ---@type number
    local covered = 0
    for _, atom in ipairs(atoms_by_candidate[candidate_index]) do
      covered = covered + atom_coverages[atom]
    end
    local cost = #candidate.filled_subcells - 2 * covered
    if cost < best_cost - COST_TIE_TOLERANCE then
      best_cost = cost
      best_character = candidate.character
    end
  end
  return best_character
end

return symbol_cell_matcher
