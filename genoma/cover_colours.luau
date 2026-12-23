--!strict
-- I due colori della copertina che suona, per gli effetti: il più vivo che
-- copra abbastanza, e il più lontano da lui fra gli altri vivi. L'area è
-- nera: un colore scuro si schiarisce quanto basta. nil senza copertina, o
-- quando è in bianco e nero: allora vale il tema.
local g = require("@genoma")
local music = require("music")

local M = {}

M.pair = g.signal(nil :: { a: string, b: string }?)

type Found = { l: number, a: number, b: number, share: number, colour: string }

local function bright(hex: string): string
    local h, s, l = g.colour.hsl(hex)
    return string.sub(g.colour.hsla(math.max(0, h), math.max(s, 0.45), math.clamp(l, 0.58, 0.82), 1), 1, 7)
end
function M.choose(colours: { Found }): { a: string, b: string }?
    local function chroma(c: Found): number return math.sqrt(c.a * c.a + c.b * c.b) end
    local vivid: { Found } = {}
    for _, c in colours do
        if chroma(c) > 0.04 and c.share > 0.01 and c.l > 0.2 then table.insert(vivid, c) end
    end
    if #vivid == 0 then return nil end
    local function weight(c: Found): number return chroma(c) * math.min(1, c.share / 0.12) ^ 0.5 end
    table.sort(vivid, function(x, y) return weight(x) > weight(y) end)
    local first = vivid[1]
    local second, far = nil :: Found?, 0.08
    for i = 2, #vivid do
        local c = vivid[i]
        local d = math.sqrt((c.a - first.a) ^ 2 + (c.b - first.b) ^ 2) * math.min(1, c.share / 0.05) ^ 0.5
        if d > far then second, far = c, d end
    end
    local a = bright(first.colour)
    if second then return { a = a, b = bright(second.colour) } end
    local c = g.colour.parse(a) or { r = 1, g = 1, b = 1 }
    return { a = a, b = string.sub(g.colour.format(c.r + (1 - c.r) * 0.5, c.g + (1 - c.g) * 0.5, c.b + (1 - c.b) * 0.5), 1, 7) }
end

local read = ""
g.effect(function()
    local path = music.cover() or ""
    if path == read then return end
    read = path
    if path == "" then
        M.pair.value = nil
        return
    end
    g.palette {
        src = path,
        size = 128,
        colours = 12,
        on_done = function(colours: { Found }?)
            if read == path then M.pair.value = if colours then M.choose(colours) else nil end
        end,
    }
end)

return M
