local ffi = require 'ffi'
local config_store = require 'scaled_markdown.core.config.config_store'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'

---@type table<string, integer>
local WINDOW_SIZE_REQUEST_BY_OS = {
  OSX = 0x40087468,
  Linux = 0x5413,
}
local WINDOW_SIZE_REQUEST = WINDOW_SIZE_REQUEST_BY_OS[ffi.os]
local TTY_DEVICE_PATH = '/dev/tty'
local READ_WRITE_FLAG = 2
---@type integer[]
local STANDARD_FILE_DESCRIPTORS = { 1, 0, 2 }
local WINSIZE_TYPE_NAME = 'scaled_markdown_winsize'

local WINSIZE_DECLARATION = [[
typedef struct {
  unsigned short row;
  unsigned short col;
  unsigned short xpixel;
  unsigned short ypixel;
} scaled_markdown_winsize;
]]
---@type table<string, string>
local C_FUNCTION_DECLARATIONS = {
  ioctl = 'int ioctl(int fd, unsigned long request, ...);',
  open = 'int open(const char *path, int flags);',
  close = 'int close(int fd);',
}

---@class terminal_cell_size
local terminal_cell_size = {}

local are_bindings_ready = false

---@class WinsizeProps
---@field row integer
---@field col integer
---@field xpixel integer
---@field ypixel integer

---@param c_name string
---@return boolean
local function is_declared(c_name)
  return (pcall(function() return ffi.C[c_name] end))
end

---@return boolean
local function declare_bindings()
  if not WINDOW_SIZE_REQUEST then return false end
  if
    not pcall(ffi.typeof, WINSIZE_TYPE_NAME)
    and not pcall(ffi.cdef, WINSIZE_DECLARATION)
  then
    return false
  end
  for c_name, declaration in pairs(C_FUNCTION_DECLARATIONS) do
    if not is_declared(c_name) and not pcall(ffi.cdef, declaration) then
      return false
    end
  end
  return true
end

are_bindings_ready = declare_bindings()

---@param file_descriptor integer
---@return CellSizeProps?
local function read_window_size(file_descriptor)
  local window_size = ffi.new(WINSIZE_TYPE_NAME) --[[@as WinsizeProps]]
  if ffi.C.ioctl(file_descriptor, WINDOW_SIZE_REQUEST, window_size) ~= 0 then
    return nil
  end
  if
    window_size.xpixel == 0
    or window_size.ypixel == 0
    or window_size.col == 0
    or window_size.row == 0
  then
    return nil
  end
  return {
    width = math.floor(window_size.xpixel / window_size.col),
    height = math.floor(window_size.ypixel / window_size.row),
  }
end

---@return CellSizeProps?
local function read_from_tty_device()
  local file_descriptor = ffi.C.open(TTY_DEVICE_PATH, READ_WRITE_FLAG)
  if file_descriptor < 0 then return nil end
  local cell_size = read_window_size(file_descriptor)
  ffi.C.close(file_descriptor)
  return cell_size
end

---@return CellSizeProps?
local function read_from_tmux_client()
  local client_props = tmux_client.probe()
  if not client_props or not client_props.cell_width then return nil end
  if not client_props.cell_height then return nil end
  return { width = client_props.cell_width, height = client_props.cell_height }
end

---@return CellSizeProps?
local function read_from_terminal()
  ---@type CellSizeProps?
  local cell_size = nil
  if are_bindings_ready then
    cell_size = read_from_tty_device()
    for _, file_descriptor in ipairs(STANDARD_FILE_DESCRIPTORS) do
      cell_size = cell_size or read_window_size(file_descriptor)
    end
  end
  return cell_size or read_from_tmux_client()
end

---@return CellSizeProps?
function terminal_cell_size.measure() return read_from_terminal() end

---@return CellSizeProps
function terminal_cell_size.resolve()
  local terminal_config = config_store.get().terminal --[[@as TerminalProps]]
  ---@type CellSizeProps
  local measured_size = read_from_terminal() or {}
  return {
    width = terminal_config.cell_width_pixels
      or measured_size.width
      or terminal_config.fallback_cell_width_pixels,
    height = terminal_config.cell_height_pixels
      or measured_size.height
      or terminal_config.fallback_cell_height_pixels,
  }
end

return terminal_cell_size
