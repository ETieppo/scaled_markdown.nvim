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

---@class PanKeysProps
---@field pan_left? string|false
---@field pan_right? string|false

---@class ImageKeysProps: PanKeysProps
---@field play? string|false
---@field open? string|false
---@field fullscreen? string|false
---@field zoom_in? string|false
---@field zoom_out? string|false

---@class VideoSoundProps
---@field enabled? boolean
---@field command? string

---@class ImagesProps
---@field enabled? boolean
---@field command? string
---@field animate? boolean
---@field smooth_scroll? boolean
---@field keys? ImageKeysProps

---@class VideosProps
---@field ffmpeg? string
---@field frame_rate? number
---@field format? VideoFormatEnum
---@field sound? VideoSoundProps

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
---@field videos? VideosProps
---@field links? LinksProps
---@field mods? table<string, ModConfigProps>
