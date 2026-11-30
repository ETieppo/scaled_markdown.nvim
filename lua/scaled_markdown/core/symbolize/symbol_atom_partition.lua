local MEMBERSHIP_SEPARATOR = ','
local WEAK_KEYS_MODE = 'k'

---@class symbol_atom_partition
local symbol_atom_partition = {}

---@type table<SymbolCandidateProps[], SymbolAtomPartitionProps>
local partition_by_candidates = setmetatable({}, { __mode = WEAK_KEYS_MODE })

---@param candidates SymbolCandidateProps[]
---@return table<integer, integer[]>
local function collect_memberships(candidates)
  ---@type table<integer, integer[]>
  local candidate_indices_by_subcell = {}
  for candidate_index, candidate in ipairs(candidates) do
    for _, subcell_index in ipairs(candidate.filled_subcells) do
      local candidate_indices = candidate_indices_by_subcell[subcell_index]
        or {}
      candidate_indices[#candidate_indices + 1] = candidate_index
      candidate_indices_by_subcell[subcell_index] = candidate_indices
    end
  end
  return candidate_indices_by_subcell
end

---@param candidates SymbolCandidateProps[]
---@return SymbolAtomPartitionProps
local function build_partition(candidates)
  ---@type table<string, integer>
  local atom_by_membership = {}
  ---@type table<integer, integer>
  local atom_by_subcell = {}
  local atom_count = 0
  for subcell_index, candidate_indices in pairs(collect_memberships(candidates)) do
    local membership = table.concat(candidate_indices, MEMBERSHIP_SEPARATOR)
    if not atom_by_membership[membership] then
      atom_count = atom_count + 1
      atom_by_membership[membership] = atom_count
    end
    atom_by_subcell[subcell_index] = atom_by_membership[membership]
  end
  ---@type integer[][]
  local atoms_by_candidate = {}
  for candidate_index, candidate in ipairs(candidates) do
    ---@type table<integer, boolean>
    local seen_atoms = {}
    ---@type integer[]
    local atoms = {}
    for _, subcell_index in ipairs(candidate.filled_subcells) do
      local atom = atom_by_subcell[subcell_index]
      if not seen_atoms[atom] then
        seen_atoms[atom] = true
        atoms[#atoms + 1] = atom
      end
    end
    atoms_by_candidate[candidate_index] = atoms
  end
  return {
    atom_by_subcell = atom_by_subcell,
    atom_count = atom_count,
    atoms_by_candidate = atoms_by_candidate,
  }
end

---@param candidates SymbolCandidateProps[]
---@return SymbolAtomPartitionProps
function symbol_atom_partition.resolve(candidates)
  local partition = partition_by_candidates[candidates]
  if not partition then
    partition = build_partition(candidates)
    partition_by_candidates[candidates] = partition
  end
  return partition
end

return symbol_atom_partition
