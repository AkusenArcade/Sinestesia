--!strict
-- Il brano che suona, in una cella in basso, e la coda in un'altra che
-- cresce da lei. Ci sono solo con una coda, e finché la mano si muove.
local g = require("@genoma")
local look = require("ui/look")
local music = require("music")

local M = {}

local player = music.player
local CLEAR = "#00000000"

M.HEIGHT = 84
M.open = g.signal(false)

local COVER, PAD, GAP, ROW = 60, 12, 12, 44

local function clock(seconds: number?): string
    if not seconds then return "–:––" end
    local s = math.floor(seconds)
    local h, m = s // 3600, s // 60 % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s % 60) end
    return string.format("%d:%02d", m, s % 60)
end

local function glyph(name: string, size: number, side: number, present: (() -> boolean)?): any
    return g.svg {
        present = present,
        overlay = true,
        attach = "corner",
        offset_x = (side - size) / 2,
        offset_y = (side - size) / 2,
        width = size,
        height = size,
        src = g.dir .. "/icons/" .. name .. ".svg",
        gradient_top = function() return look.gradient_top(look.primary()) end,
        gradient_bottom = function() return look.gradient_bottom(look.primary()) end,
    }
end

local function round(t: { [string]: any }): any
    local SIDE = 34
    local over = g.signal(false)
    local function can(): boolean return t.can == nil or t.can() end
    return g.capsule {
        id = t.id,
        role = "button",
        name = t.name,
        width = SIDE,
        height = SIDE,
        radius = look.round(SIDE / 2),
        opacity = function() return if can() then 1 else 0.4 end,
        fill = function() return if over.value and can() then g.colour.alpha(look.text(), 0.08) else CLEAR end,
        rim_top = CLEAR,
        rim_bottom = CLEAR,
        transition = { fill = "ui_change", opacity = "ui_change" },
        on_hover = function(on: boolean) over.value = on end,
        on_press = function() end,
        on_click = function(button: number) if button == 272 then t.on_click() end end,
        g.box { overlay = true, attach = "corner", width = SIDE, height = SIDE, table.unpack(t.glyphs(SIDE)) },
    }
end

local function words(t: { [string]: any }): any
    return g.text {
        text = t.text,
        max_width = t.width,
        color = t.color,
        font = look.expressive,
        size = t.size,
        weight = t.weight or 400,
    }
end

-- La copertina, o il glifo dove non c'è.
local function cover(side: number): any
    return g.capsule {
        id = "cover",
        role = "button",
        name = "La coda",
        width = side,
        height = side,
        radius = look.round(10),
        clip = true,
        fill = function() return g.colour.alpha(look.background(), 0.6) end,
        rim_top = function() return if M.open.value then look.primary() else CLEAR end,
        rim_bottom = function() return if M.open.value then look.primary() else CLEAR end,
        on_press = function() end,
        on_click = function(button: number)
            if button == 272 then M.open.value = not g.untracked(function() return M.open.value end) end
        end,
        g.box {
            overlay = true,
            attach = "corner",
            width = side,
            height = side,
            present = function() return music.cover() == nil end,
            glyph("sinestesia", 26, side),
        },
        g.image {
            overlay = true,
            attach = "corner",
            present = function() return music.cover() ~= nil end,
            src = function() return music.cover() or "" end,
            width = side,
            height = side,
            radius = look.round(10),
            fit = "cover",
        },
    }
end

-- La linea del tempo. `width()` quanto è lunga.
local function line(width: () -> number): any
    local TALL = 16
    local held = g.signal(nil :: number?)
    local function along(): number
        if held.value then return held.value :: number end
        local d = player.duration
        return if d and d > 0 then math.clamp(player.position / d, 0, 1) else 0
    end
    return g.box {
        id = "line",
        role = "slider",
        name = "Posizione",
        width = width,
        height = TALL,
        isolate = true,
        -- La mano porta il segno; il salto si fa quando lascia: un salto a
        -- ogni passo sarebbe un gracchiare.
        on_press = function(button: number, x: number)
            if button == 272 then held.value = math.clamp(x / width(), 0, 1) end
        end,
        on_drag = function(x: number)
            if g.untracked(function() return held.value end) then held.value = math.clamp(x / width(), 0, 1) end
        end,
        on_release = function()
            local to, d = g.untracked(function() return held.value end), g.untracked(function() return player.duration end)
            held.value = nil
            if to and d then music.seek_to(to * d) end
        end,
        on_click = function() end,
        g.capsule { overlay = true, attach = "corner", offset_y = TALL / 2 - 1.5, width = width, height = 3, radius = look.round(1.5), fill = function() return g.colour.alpha(look.line(), 0.55) end, rim_top = CLEAR, rim_bottom = CLEAR },
        g.capsule {
            overlay = true,
            attach = "corner",
            offset_y = TALL / 2 - 1.5,
            width = function() return math.max(3, width() * along()) end,
            height = 3,
            radius = look.round(1.5),
            fill = function() return look.gradient_top(look.primary()) end,
            fill_bottom = function() return look.gradient_bottom(look.primary()) end,
            rim_top = CLEAR,
            rim_bottom = CLEAR,
        },
    }
end

local function time(text: () -> string, side: string): any
    return g.box {
        width = 44,
        direction = "row",
        justify = side,
        g.text { text = text, color = look.text_faint, font = look.technical, size = 10, tabular = true },
    }
end

-- t: shown(), x(), y(), width(), hold(inside).
function M.cell(t: { [string]: any }): any
    local function room(): number return t.width() - PAD * 2 - COVER - GAP end
    local function text_w(): number return math.max(40, room() - 3 * 34 - GAP) end
    return g.capsule {
        id = "song",
        overlay = true,
        attach = "corner",
        present = t.present,
        offset_x = t.x,
        offset_y = t.y,
        width = t.width,
        height = M.HEIGHT,
        radius = look.round(look.radius_panel),
        opacity = function() return if t.shown() then 1 else 0 end,
        transition = { opacity = "ui_change" },
        fill = look.glass,
        rim_top = look.rim,
        rim_bottom = look.line,
        backdrop_blur = 14,
        on_hover = function(inside: boolean) t.hold(inside) end,
        on_press = function() end,
        on_click = function() end,
        direction = "row",
        align = "center",
        padding = PAD,
        gap = GAP,
        cover(COVER),
        g.box {
            direction = "column",
            align = "stretch",
            width = room,
            gap = 6,
            g.box {
                direction = "row",
                align = "center",
                justify = "between",
                height = 38,
                g.box {
                    direction = "column",
                    align = "start",
                    width = text_w,
                    gap = 2,
                    words { text = music.title, width = text_w, color = look.text, size = 15, weight = 500 },
                    words {
                        text = function()
                            local who, what = music.artist(), music.album()
                            return if who ~= "" and what ~= "" then who .. " · " .. what else who .. what
                        end,
                        width = text_w,
                        color = look.text_muted,
                        size = 12,
                    },
                },
                g.box {
                    direction = "row",
                    round { id = "previous", name = "Precedente", on_click = function() music.go(-1) end, glyphs = function(s) return { glyph("previous", 18, s) } end },
                    round {
                        id = "play",
                        name = "Suona o ferma",
                        on_click = music.toggle,
                        glyphs = function(s)
                            return {
                                glyph("play", 18, s, function() return not player.playing end),
                                glyph("pause", 18, s, function() return player.playing end),
                            }
                        end,
                    },
                    round { id = "next", name = "Successivo", can = function() return music.beside(1) end, on_click = function() music.go(1) end, glyphs = function(s) return { glyph("next", 18, s) } end },
                },
            },
            g.box {
                direction = "row",
                align = "center",
                time(function() return clock(player.position) end, "start"),
                line(function() return math.max(20, room() - 88) end),
                time(function() return clock(player.duration) end, "end"),
            },
        },
    }
end

-- La coda, sopra la cella del brano. t: present(), shown(), x(), bottom(),
-- width(), most(), hold(inside).
function M.queue(t: { [string]: any }): any
    local INSET = 8
    local function tall(): number return math.min(#music.queue.value * ROW + INSET * 2, t.most()) end
    local function height(): number return if t.shown() then tall() else 0 end
    local function row(item: () -> music.Song, index: () -> number): any
        local over = g.signal(false)
        local function on(): boolean return music.at.value == item().id end
        local function text_w(): number return math.max(40, t.width() - INSET * 2 - 24 - 30 - 56) end
        return g.capsule {
            role = "button",
            name = g.untracked(item).title,
            width = function() return t.width() - INSET * 2 end,
            height = ROW,
            direction = "row",
            align = "center",
            padding_x = 12,
            radius = look.round(12),
            fill = function()
                if on() then return g.colour.alpha(look.primary(), 0.16) end
                return if over.value then g.colour.alpha(look.text(), 0.06) else CLEAR
            end,
            rim_top = CLEAR,
            rim_bottom = CLEAR,
            transition = { fill = "ui_change" },
            on_hover = function(inside: boolean) over.value = inside end,
            on_press = function() end,
            on_click = function(button: number) if button == 272 then music.play(g.untracked(item)) end end,
            g.box {
                width = 30,
                direction = "row",
                justify = "start",
                g.text {
                    text = function() return tostring(index()) end,
                    color = function() return if on() then look.primary() else look.text_faint() end,
                    font = look.technical,
                    size = 10,
                    tabular = true,
                },
            },
            g.box {
                direction = "column",
                align = "start",
                width = text_w,
                gap = 1,
                words { text = function() return item().title end, width = text_w, size = 13, color = function() return if on() then look.primary() else look.text() end },
                g.box {
                    present = function() return (item().artist or item().album) ~= nil end,
                    words { text = function() return item().artist or item().album or "" end, width = text_w, size = 11, color = look.text_faint },
                },
            },
            g.box {
                width = 56,
                direction = "row",
                justify = "end",
                g.text { text = function() local d = item().duration return if d then clock(d) else "" end, color = look.text_faint, font = look.technical, size = 10, tabular = true },
            },
        }
    end
    return g.capsule {
        id = "queue",
        overlay = true,
        attach = "corner",
        present = t.present,
        offset_x = t.x,
        offset_y = function() return t.bottom() - height() end,
        width = t.width,
        height = height,
        radius = look.round(look.radius_panel),
        opacity = function() return if t.shown() then 1 else 0 end,
        transition = {
            height = function() return if t.shown() then "cell_open" else "cell_close" end,
            offset_y = function() return if t.shown() then "cell_open" else "cell_close" end,
            opacity = function() return if t.shown() then "panel_fade" else "cell_close" end,
        },
        clip = true,
        fill = look.glass,
        rim_top = look.rim,
        rim_bottom = look.line,
        backdrop_blur = 14,
        on_hover = function(inside: boolean) t.hold(inside) end,
        on_press = function() end,
        on_click = function() end,
        g.list {
            overlay = true,
            attach = "corner",
            offset_x = INSET,
            offset_y = INSET,
            width = function() return t.width() - INSET * 2 end,
            height = function() return math.max(0, tall() - INSET * 2) end,
            clip = true,
            row_height = ROW,
            count = function() return #music.queue.value end,
            item = function(i: number) return music.queue.value[i] end,
            key = function(song: music.Song) return song.id end,
            reveal = music.place,
            row = row,
        },
    }
end

return M
