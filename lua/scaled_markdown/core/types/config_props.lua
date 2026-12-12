---@meta

---@class RevealProps
---@field cursor_line? boolean
---@field visual_selection? boolean

---@class GradientProps
---@field steps? integer
---@field colors? string|string[]
---@field fill_foreground? string

---@class TerminalProps
---@field cell_width_pixels? integer
---@field cell_height_pixels? integer
---@field fallback_cell_width_pixels? integer
---@field fallback_cell_height_pixels? integer
---@field allow_tmux_passthrough? boolean
---@field graphics_protocol? GraphicsProtocolEnum

---@class ImageKeysProps
---@field play? string|false
---@field open? string|false
---@field fullscreen? string|false
---@field pan_left? string|false
---@field pan_right? string|false
---@field zoom_in? string|false
---@field zoom_out? string|false

---@class ImagesProps
---@field enabled? boolean
---@field command? string
---@field animate? boolean
---@field ffmpeg? string
---@field video_frame_rate? number
---@field smooth_scroll? boolean
---@field keys? ImageKeysProps

---@class DiagramProps
---@field enabled? boolean
---@field command? string
---@field puppeteer_config? string

---@class LinkKeysProps
---@field follow? string|false

---@class LinksProps
---@field keys? LinkKeysProps

---@class ConfigProps
---@field enabled? boolean
---@field file_types? string[]
---@field renderer? RendererEnum
---@field max_width? integer
---@field reveal? RevealProps
---@field window_options? WindowOptionsProps
---@field gradient? GradientProps
---@field terminal? TerminalProps
---@field images? ImagesProps
---@field diagrams? table<string, DiagramProps>
---@field links? LinksProps
---@field mods? table<string, ModConfigProps>
