--!strict
-- La musica sul bus di sessione (MPRIS) finché c'è una coda: la cellula
-- media di Bioma la mostra, i tasti multimediali la comandano. Senza coda
-- Sinestesia ascolta soltanto, e sul bus non c'è.
local g = require("@genoma")
local music = require("music")

local ROOT = "org.mpris.MediaPlayer2"
local PLAYER = "org.mpris.MediaPlayer2.Player"
local player = music.player
local v = g.dbus.variant

local function us(seconds: number?): number return math.floor((seconds or 0) * 1e6) end
local function status(): string
    if player.playing then return "Playing" end
    if player.state == "paused" then return "Paused" end
    return "Stopped"
end
-- L'URI file:// di un percorso.
local function uri(path: string): string
    return "file://" .. string.gsub(path, "[^%w%-%._~/]", function(c: string) return string.format("%%%02X", string.byte(c)) end)
end

local function metadata(): { [string]: any }
    local song = music.now()
    if not song then return { ["mpris:trackid"] = v("o", "/org/mpris/MediaPlayer2/TrackList/NoTrack") } end
    local out: { [string]: any } = {
        ["mpris:trackid"] = v("o", `/dev/akusen/sinestesia/track/{song.id}`),
        ["xesam:title"] = v("s", music.title()),
        ["xesam:url"] = v("s", uri(song.path)),
    }
    if music.artist() ~= "" then out["xesam:artist"] = v("as", g.array({ music.artist() })) end
    if music.album() ~= "" then out["xesam:album"] = v("s", music.album()) end
    if player.duration then out["mpris:length"] = v("x", us(player.duration)) end
    local art = music.cover()
    if art then out["mpris:artUrl"] = v("s", uri(art)) end
    return out
end

local function serve(): any
    local function can(): boolean return true end
    local function no(): boolean return false end
    return g.dbus.serve {
        bus = "session",
        name = "org.mpris.MediaPlayer2.sinestesia",
        path = "/org/mpris/MediaPlayer2",
        queue = true,
        interfaces = {
            [ROOT] = {
                methods = {
                    Raise = { args = "", returns = "", call = function() end },
                    Quit = { args = "", returns = "", call = function() end },
                },
                properties = {
                    CanQuit = { signature = "b", get = no },
                    CanRaise = { signature = "b", get = no },
                    HasTrackList = { signature = "b", get = no },
                    Identity = { signature = "s", get = function() return "Sinestesia" end },
                    DesktopEntry = { signature = "s", get = function() return "dev.akusen.sinestesia" end },
                    SupportedUriSchemes = { signature = "as", get = function() return g.array({ "file" }) end },
                    SupportedMimeTypes = { signature = "as", get = function() return g.array({}) end },
                },
            },
            [PLAYER] = {
                methods = {
                    Next = { args = "", returns = "", call = function() music.go(1) end },
                    Previous = { args = "", returns = "", call = function() music.go(-1) end },
                    Pause = { args = "", returns = "", call = function() player:pause() end },
                    Play = { args = "", returns = "", call = function() if not player.playing then music.toggle() end end },
                    PlayPause = { args = "", returns = "", call = music.toggle },
                    Stop = { args = "", returns = "", call = function() player:pause() end },
                    Seek = { args = "x", returns = "", call = function(by: number) music.seek_by(by / 1e6) end },
                    SetPosition = { args = "ox", returns = "", call = function(_: string, at: number) music.seek_to(at / 1e6) end },
                    OpenUri = { args = "s", returns = "", call = function() end },
                },
                properties = {
                    PlaybackStatus = { signature = "s", get = status },
                    Rate = { signature = "d", get = function() return 1 end },
                    MinimumRate = { signature = "d", get = function() return 1 end },
                    MaximumRate = { signature = "d", get = function() return 1 end },
                    Metadata = { signature = "a{sv}", get = metadata },
                    Volume = { signature = "d", get = function() return player.volume end, set = function(x: number) player.volume = math.clamp(x, 0, 1) end },
                    Position = { signature = "x", get = function() return us(player.position) end },
                    CanGoNext = { signature = "b", get = function() return music.beside(1) end },
                    CanGoPrevious = { signature = "b", get = function() return music.beside(-1) end },
                    CanPlay = { signature = "b", get = can },
                    CanPause = { signature = "b", get = can },
                    CanSeek = { signature = "b", get = can },
                    CanControl = { signature = "b", get = can },
                },
                signals = { Seeked = "x" },
            },
        },
    }
end

-- Quello che un effetto apre si chiude quando l'effetto rifà il giro: segue
-- solo l'esserci di una coda, che non cambia a ogni brano o tag letto.
local served: any = nil
local there = g.signal(false)
g.watch(function() return #music.queue.value > 0 end, function(on: boolean) there.value = on end)
g.effect(function()
    served = if there.value then serve() else nil
end)
local function changed(names: { string })
    if served then served:changed(PLAYER, names) end
end
g.watch(status, function() changed({ "PlaybackStatus" }) end)
g.watch(function() return { music.at.value, music.title(), music.artist(), music.album(), music.cover() or "", player.duration or 0, music.place(), #music.queue.value } end, function()
    changed({ "Metadata", "CanGoNext", "CanGoPrevious" })
end)
g.watch(function() return player.volume end, function() changed({ "Volume" }) end)
music.on_seeked = function(at: number)
    if served then served:emit(PLAYER, "Seeked", us(at)) end
end
g.cleanup(function() if served then served:close() end end)

return {}
