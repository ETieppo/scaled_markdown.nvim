local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local screen_cell_reader =
  require 'scaled_markdown.core.render.screen_cell_reader'
local screen_image_geometry =
  require 'scaled_markdown.core.render.screen_image_geometry'
local synchronized_frame =
  require 'scaled_markdown.core.terminal.synchronized_frame'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_escape = require 'scaled_markdown.core.terminal.terminal_escape'

local PLACEMENT_SIGNATURE_FORMAT = '%d/%s@%d,%d'
local WHOLE_IMAGE = '*'
local SIGNATURE_SEPARATOR = ';'
local EMPTY_SIGNATURE = ''
local CLEAR_AND_REDRAW_COMMAND = 'mode'

---@class positioned_image_painter
local positioned_image_painter = {}

local painted_signature = EMPTY_SIGNATURE
---@type table<string, ScreenCellsProps>
local painted_cells_by_entry = {}
local is_paint_scheduled = false
local needs_repaint = false
local needs_damage_check = false
---@type fun(screen_placements: ScreenImagePlacementProps[])?
local painted_listener = nil

---@param screen_placements ScreenImagePlacementProps[]
local function report_painted(screen_placements)
  if painted_listener then painted_listener(screen_placements) end
end

local function forget_painted()
  painted_signature = EMPTY_SIGNATURE
  painted_cells_by_entry = {}
  needs_repaint = false
  needs_damage_check = false
end

---@param screen_placement ScreenImagePlacementProps
---@return string
function positioned_image_painter.entry_of(screen_placement)
  return PLACEMENT_SIGNATURE_FORMAT:format(
    screen_placement.image_id,
    screen_placement.strip or WHOLE_IMAGE,
    screen_placement.screen_row,
    screen_placement.screen_col
  )
end

---@param entries string[]
---@return boolean
local function drops_painted_entry(entries)
  ---@type table<string, boolean>
  local is_kept = {}
  for _, entry in ipairs(entries) do
    is_kept[entry] = true
  end
  for entry in pairs(painted_cells_by_entry) do
    if not is_kept[entry] then return true end
  end
  return false
end

---@param entries string[]
---@param screen_placements ScreenImagePlacementProps[]
local function remember_painted(entries, screen_placements)
  painted_cells_by_entry = {}
  for index, entry in ipairs(entries) do
    painted_cells_by_entry[entry] =
      screen_cell_reader.read(screen_placements[index])
  end
end

---@param entries string[]
---@param screen_placements ScreenImagePlacementProps[]
---@return ScreenImagePlacementProps[]
local function collect_damaged(entries, screen_placements)
  ---@type ScreenImagePlacementProps[]
  local damaged = {}
  for index, entry in ipairs(entries) do
    local screen_placement = screen_placements[index]
    local cells = screen_cell_reader.read(screen_placement)
    if
      screen_cell_reader.is_overwritten(painted_cells_by_entry[entry], cells)
    then
      damaged[#damaged + 1] = screen_placement
    end
    painted_cells_by_entry[entry] = cells
  end
  return damaged
end

---@param image PositionedImageProps
---@param strip integer?
---@return string?
local function take_payload(image, strip)
  if strip then return (image.strips or {})[strip] end
  if image.payload == image.shown_payload then return nil end
  if image.shown_payload then image.shown_payload = image.payload end
  return image.payload
end

---@param screen_placements ScreenImagePlacementProps[]
---@return string
local function build_images(screen_placements)
  ---@type string[]
  local parts = { terminal_escape.SAVE_CURSOR }
  for _, screen_placement in ipairs(screen_placements) do
    local image = graphics_image_registry.positioned(screen_placement.image_id)
    local payload = image and take_payload(image, screen_placement.strip)
    if payload then
      parts[#parts + 1] = terminal_escape.move_cursor_to(
        screen_placement.screen_row,
        screen_placement.screen_col
      )
      parts[#parts + 1] = payload
    end
  end
  if #parts == 1 then return '' end
  parts[#parts + 1] = terminal_escape.RESTORE_CURSOR
  return table.concat(parts)
end

---@param screen_placements ScreenImagePlacementProps[]
---@return string
function positioned_image_painter.build_output(screen_placements)
  return synchronized_frame.wrap(build_images(screen_placements))
end

local function clear_and_redraw() vim.cmd(CLEAR_AND_REDRAW_COMMAND) end

---@param entries string[]
---@param signature string
---@param screen_placements ScreenImagePlacementProps[]
local function repaint_all(entries, signature, screen_placements)
  if #entries == 0 and next(painted_cells_by_entry) == nil then
    forget_painted()
    return
  end
  local has_dropped = drops_painted_entry(entries)
  local sends_all = has_dropped or needs_repaint
  painted_signature = signature
  synchronized_frame.draw(
    has_dropped and clear_and_redraw or synchronized_frame.flush,
    function()
      return build_images(
        sends_all and screen_placements
          or collect_damaged(entries, screen_placements)
      )
    end
  )
  remember_painted(entries, screen_placements)
  needs_repaint = false
  needs_damage_check = false
end

---@param screen_placement ScreenImagePlacementProps
---@return boolean
local function is_placeholder(screen_placement)
  local image = graphics_image_registry.positioned(screen_placement.image_id)
  return image ~= nil and image.shown_payload ~= nil
end

---@param screen_placements ScreenImagePlacementProps[]
---@return ScreenImagePlacementProps[]
local function show_placeholders(screen_placements)
  ---@type ScreenImagePlacementProps[]
  local placeholders = {}
  ---@type ScreenImagePlacementProps[]
  local drawn_placements = {}
  for _, screen_placement in ipairs(screen_placements) do
    local group = is_placeholder(screen_placement) and placeholders
      or drawn_placements
    group[#group + 1] = screen_placement
  end
  local images = build_images(placeholders)
  if images ~= '' then vim.api.nvim_ui_send(synchronized_frame.wrap(images)) end
  return drawn_placements
end

---@return boolean is_changed
---@return string[] entries
---@return ScreenImagePlacementProps[] drawn_placements
local function paint_changed()
  local protocol = terminal_capability.protocol()
  if protocol == GRAPHICS_PROTOCOL_ENUM.NONE then
    positioned_image_painter.reset()
    return true, {}, {}
  end
  local screen_placements = screen_image_geometry.collect()
  local drawn_placements = show_placeholders(screen_placements)
  local entries =
    vim.tbl_map(positioned_image_painter.entry_of, drawn_placements)
  local signature = table.concat(entries, SIGNATURE_SEPARATOR)
  local is_changed = signature ~= painted_signature or needs_repaint
  if is_changed then repaint_all(entries, signature, drawn_placements) end
  if is_changed or protocol == GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER then
    report_painted(screen_placements)
  end
  return is_changed, entries, drawn_placements
end

function positioned_image_painter.paint()
  local is_changed, entries, screen_placements = paint_changed()
  if is_changed or not needs_damage_check then return end
  needs_damage_check = false
  local damaged = collect_damaged(entries, screen_placements)
  if #damaged == 0 then return end
  vim.api.nvim_ui_send(positioned_image_painter.build_output(damaged))
end

function positioned_image_painter.redraw()
  local is_changed, entries, screen_placements = paint_changed()
  if is_changed or #screen_placements == 0 then return end
  synchronized_frame.draw(synchronized_frame.flush, function()
    needs_damage_check = false
    return build_images(collect_damaged(entries, screen_placements))
  end)
end

function positioned_image_painter.schedule()
  if is_paint_scheduled then return end
  is_paint_scheduled = true
  vim.schedule(function()
    is_paint_scheduled = false
    positioned_image_painter.paint()
  end)
end

function positioned_image_painter.request_repaint()
  needs_repaint = true
  positioned_image_painter.schedule()
end

function positioned_image_painter.request_damage_check()
  needs_damage_check = true
  positioned_image_painter.schedule()
end

function positioned_image_painter.reset()
  forget_painted()
  report_painted {}
end

---@param listener fun(screen_placements: ScreenImagePlacementProps[])
function positioned_image_painter.set_painted_listener(listener)
  painted_listener = listener
end

return positioned_image_painter
