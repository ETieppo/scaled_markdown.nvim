local html_highlight = require 'scaled_markdown.core.html.html_highlight'

local GROUPS = html_highlight.GROUPS
local KEYBOARD_PADDING = ' '

---@type HtmlRenderConfigProps
local DEFAULT_HTML_CONFIG = {
  elements = {
    b = { highlight = GROUPS.BOLD },
    strong = { highlight = GROUPS.BOLD },
    summary = { highlight = GROUPS.BOLD },
    h1 = { highlight = GROUPS.BOLD },
    h2 = { highlight = GROUPS.BOLD },
    h3 = { highlight = GROUPS.BOLD },
    h4 = { highlight = GROUPS.BOLD },
    h5 = { highlight = GROUPS.BOLD },
    h6 = { highlight = GROUPS.BOLD },
    i = { highlight = GROUPS.ITALIC },
    em = { highlight = GROUPS.ITALIC },
    cite = { highlight = GROUPS.ITALIC },
    var = { highlight = GROUPS.ITALIC },
    dfn = { highlight = GROUPS.ITALIC },
    u = { highlight = GROUPS.UNDERLINE },
    ins = { highlight = GROUPS.UNDERLINE },
    s = { highlight = GROUPS.STRIKETHROUGH },
    del = { highlight = GROUPS.STRIKETHROUGH },
    strike = { highlight = GROUPS.STRIKETHROUGH },
    mark = { highlight = GROUPS.MARK },
    kbd = { highlight = GROUPS.KEYBOARD, padding = KEYBOARD_PADDING },
    code = { highlight = GROUPS.CODE },
    samp = { highlight = GROUPS.CODE },
    tt = { highlight = GROUPS.CODE },
    sub = { highlight = GROUPS.SCRIPT },
    sup = { highlight = GROUPS.SCRIPT },
    small = { highlight = GROUPS.SMALL },
    a = { highlight = GROUPS.LINK, icon = '🔗' },
    img = { icon = '󰋫 ' },
    video = { icon = '󰕧 ' },
  },
  conceal_comments = false,
}

return DEFAULT_HTML_CONFIG
