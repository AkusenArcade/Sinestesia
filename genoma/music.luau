--!strict
-- La musica che Sinestesia suona: i file e le cartelle con cui è aperta
-- (docs/player-plan.md). Nessuna libreria: aprire altro sostituisce la coda.
--
-- Una cartella suona per album, disco e numero di traccia, poi per nome; le
-- sottocartelle comprese, una dopo l'altra. I file scelti a mano restano
-- nell'ordine dato.
local g = require("@genoma")

local M = {}

export type Song = {
    id: number,
    path: string,
    -- Il nome del file, finché i tag non dicono il titolo.
    title: string,
    artist: string?,
    album: string?,
    disc: number?,
    track: number?,
    duration: number?,
    -- La cartella è in ordine (i suoi tag letti), o i file sono dati a mano.
    group: number,
    -- Non si è potuto leggere: non si mette in fila, si prova al suo turno.
    broken: boolean?,
}

M.queue = g.signal({} :: { Song })
-- L'id di quella che suona, 0 se nessuna.
M.at = g.signal(0)
-- Qualcosa da dire a chi guarda, per poco ("" per niente).
M.notice = g.signal("")

local SOUNDS: { [string]: boolean } = {}
for e in string.gmatch("mp3 flac ogg oga opus m4a m4b aac wav wma aif aiff ape wv mka mpc alac dsf dff tta spx", "%S+") do SOUNDS[e] = true end
local COVERS = { cover = 1, folder = 2, front = 3, album = 4 }
local PICTURES = { jpg = true, jpeg = true, png = true, webp = true }

local function name_of(path: string): string return string.match(path, "[^/]+$") or path end
local function folder_of(path: string): string return string.match(path, "^(.*)/[^/]*$") or "" end
local function ending(path: string): string return string.lower(string.match(path, "%.([^./]+)$") or "") end
local function bare(path: string): string return string.match(name_of(path), "^(.+)%.[^.]+$") or name_of(path) end

-- I nomi come li ordina una persona: "2" prima di "10", senza maiuscole.
local function natural(a: string, b: string): boolean
    local x, y = string.lower(a), string.lower(b)
    local i, j = 1, 1
    while i <= #x and j <= #y do
        local n, m = string.match(x, "^%d+", i), string.match(y, "^%d+", j)
        if n and m then
            local p, q = tonumber(n) :: number, tonumber(m) :: number
            if p ~= q then return p < q end
            i += #n
            j += #m
        else
            local c, d = string.byte(x, i), string.byte(y, j)
            if c ~= d then return c < d end
            i += 1
            j += 1
        end
    end
    if #x - i ~= #y - j then return #x - i < #y - j end
    return a < b
end
M._natural = natural

local function by_album(a: Song, b: Song): boolean
    local x, y = a.album or "", b.album or ""
    if x ~= y then
        -- Chi non dice l'album viene dopo.
        if x == "" or y == "" then return y == "" end
        return natural(x, y)
    end
    local p, q = a.disc or 1, b.disc or 1
    if p ~= q then return p < q end
    p, q = a.track or math.huge, b.track or math.huge
    if p ~= q then return p < q end
    return natural(name_of(a.path), name_of(b.path))
end
M._by_album = by_album

-- ---- Chi suona -------------------------------------------------------------------

local function now(): Song?
    for _, s in M.queue.value do
        if s.id == M.at.value then return s end
    end
    return nil
end
M.now = now
local function place(): number
    for i, s in M.queue.value do
        if s.id == M.at.value then return i end
    end
    return 0
end
M.place = place

local player: any
-- Quanti file di fila non si sono potuti suonare: a coda finita ci si ferma.
local refused = 0
local saying: any = nil
local function say(text: string)
    M.notice.value = text
    if saying then saying:stop() end
    saying = g.after(4, function()
        saying = nil
        M.notice.value = ""
    end)
end

local start: (song: Song) -> ()
local arm: () -> ()
local function next_song(by: number): Song?
    return g.untracked(function() return M.queue.value[place() + by] end)
end
function M.beside(by: number): boolean return M.queue.value[place() + by] ~= nil end

local function failed()
    local song = g.untracked(now)
    refused += 1
    if song then say("Non si può suonare: " .. song.title) end
    local after = next_song(1)
    if after and refused < #g.untracked(function() return M.queue.value end) then
        -- Fuori da chi racconta l'errore: open rifà il player.
        g.after(0, function() start(after) end)
    end
end

player = g.player {
    playing = false,
    background = true,
    on_ended = function()
        refused = 0
        local after = next_song(1)
        if after then g.after(0, function() start(after) end) end
    end,
    -- La successiva è già partita, senza pausa.
    on_next = function(src: string)
        refused = 0
        local song = next_song(1)
        if not song or song.path ~= src then
            song = nil
            for _, s in g.untracked(function() return M.queue.value end) do
                if s.path == src then
                    song = s
                    break
                end
            end
        end
        if song then M.at.value = song.id end
        arm()
    end,
    on_error = failed,
}
M.player = player

-- La successiva si dice al player prima, e parte senza pausa: un album
-- dal vivo resta intero.
function arm()
    if g.untracked(function() return M.at.value end) == 0 then return end
    local after = next_song(1)
    pcall(function() player:queue(if after and not after.broken then after.path else nil) end)
end
g.watch(function() return player.position > 0.2 end, function(on: boolean) if on then refused = 0 end end)

function start(song: Song)
    M.at.value = song.id
    local ok = pcall(function()
        player:open(song.path)
        player:play()
    end)
    if ok then arm() else failed() end
end
M.play = start

function M.seek_to(at: number)
    local d = g.untracked(function() return player.duration end)
    at = math.max(0, if d then math.min(at, d) else at)
    player:seek(at, { exact = true })
    if M.on_seeked then M.on_seeked(at) end
end
M.on_seeked = nil :: ((at: number) -> ())?
function M.seek_by(by: number) M.seek_to(g.untracked(function() return player.position end) + by) end

function M.toggle()
    if g.untracked(function() return player.state end) == "ended" then
        M.seek_to(0)
        player:play()
    elseif g.untracked(function() return M.at.value end) ~= 0 then
        player:toggle()
    end
end
-- La successiva (1) o la precedente (-1): indietro, dopo tre secondi, vuol
-- dire da capo.
function M.go(by: number)
    if by < 0 and (g.untracked(function() return player.position end) > 3 or not next_song(by)) then
        M.seek_to(0)
        return
    end
    local song = next_song(by)
    if song then start(song) end
end

-- ---- La copertina ----------------------------------------------------------------

-- Quella dentro il file, o l'immagine accanto (cover.jpg, folder.png).
local beside: { [string]: string } = {}
function M.cover(): string?
    local song = now()
    if not song then return nil end
    return player.tags.cover or beside[folder_of(song.path)]
end
-- Quello che il file dice ora, sopra quello che se ne sapeva.
function M.title(): string
    local song = now()
    return if song then player.tags.title or song.title else ""
end
function M.artist(): string
    local song = now()
    return if song then player.tags.artist or song.artist or "" else ""
end
function M.album(): string
    local song = now()
    return if song then player.tags.album or song.album or "" else ""
end

-- ---- Aprire ----------------------------------------------------------------------

local last_id = 0
local opening = 0

-- I file di ogni percorso: "a" ne comincia uno, "f" è un file dato, "d" uno
-- trovato in una cartella (nascosti esclusi), "c" un'immagine accanto a un
-- file dato.
local FIND = [[
for p; do
    printf 'a\n'
    if [ -d "$p" ]; then
        find -L "${p%/}/" -mindepth 1 -name '.*' -prune -o -type f -printf 'd%p\n' 2>/dev/null
    elif [ -e "$p" ]; then
        printf 'f%s\n' "$p"
        find -L "$(dirname -- "$p")/" -mindepth 1 -maxdepth 1 -type f \( -iname 'cover.*' -o -iname 'folder.*' -o -iname 'front.*' -o -iname 'album.*' \) -printf 'c%p\n' 2>/dev/null
    fi
done
:]]

type Group = { songs: { Song }, folder: string, given: boolean }

local function picture(path: string, best: { [string]: number })
    if not PICTURES[ending(path)] then return end
    local rank = COVERS[string.lower(bare(path))]
    local folder = folder_of(path)
    if rank and rank < (best[folder] or 99) then
        best[folder] = rank
        beside[folder] = path
    end
end

local function gather(lines: { string }): { Group }
    local groups: { Group } = {}
    local best: { [string]: number } = {}
    local found: { [string]: { string } } = {}
    local function song(path: string, group: number): Song
        last_id += 1
        return { id = last_id, path = path, title = bare(path), group = group }
    end
    -- Le cartelle di un percorso, in ordine di nome, poi i loro file.
    local function settle()
        local folders = {}
        for folder in found do table.insert(folders, folder) end
        table.sort(folders, natural)
        for _, folder in folders do
            local paths = found[folder]
            table.sort(paths, function(a, b) return natural(name_of(a), name_of(b)) end)
            local group: Group = { songs = {}, folder = folder, given = false }
            for _, p in paths do table.insert(group.songs, song(p, #groups + 1)) end
            table.insert(groups, group)
        end
        found = {}
    end
    for _, line in lines do
        local kind, path = string.sub(line, 1, 1), string.sub(line, 2)
        if kind == "a" then
            settle()
        elseif kind == "d" and SOUNDS[ending(path)] then
            local folder = folder_of(path)
            found[folder] = found[folder] or {}
            table.insert(found[folder], path)
        elseif kind == "f" then
            local group = groups[#groups]
            if not group or not group.given then
                group = { songs = {}, folder = "", given = true }
                table.insert(groups, group)
            end
            table.insert(group.songs, song(path, #groups))
        else
            picture(path, best)
        end
    end
    settle()
    return groups
end

local function show(groups: { Group })
    local all: { Song } = {}
    for _, group in groups do
        for _, s in group.songs do table.insert(all, s) end
    end
    M.queue.value = all
    arm()
end

-- I tag di un gruppo dopo l'altro: ogni cartella va in ordine quando si
-- sanno tutti i suoi. `first` dopo il primo.
local function learn(groups: { Group }, ticket: number, first: () -> ())
    local function group_at(i: number)
        local group = groups[i]
        if not group or ticket ~= opening then return end
        local files, known = {}, {}
        for _, s in group.songs do table.insert(files, s.path) end
        g.tags {
            files = files,
            on_file = function(path: string, tags: { [string]: any }?) known[path] = tags end,
            on_done = function()
                if ticket ~= opening then return end
                for k, s in group.songs do
                    local t = known[s.path]
                    if t then
                        group.songs[k] = {
                            id = s.id, path = s.path, group = s.group,
                            title = t.title or s.title,
                            artist = t.artist or t.album_artist, album = t.album,
                            disc = t.disc, track = t.track, duration = t.duration,
                        }
                    else
                        s.broken = true
                    end
                end
                if not group.given then table.sort(group.songs, by_album) end
                show(groups)
                if i == 1 then first() end
                group_at(i + 1)
            end,
        }
    end
    group_at(1)
end

-- `on_found`: c'è qualcosa da suonare.
function M.open(paths: { string }, on_found: (() -> ())?)
    if #paths == 0 then return end
    opening += 1
    local ticket = opening
    local lines: { string } = {}
    local command = { "sh", "-c", FIND, "find" }
    for _, p in paths do table.insert(command, p) end
    g.process {
        command = command,
        on_line = function(line: string) table.insert(lines, line) end,
        on_exit = function()
            if ticket ~= opening then return end
            local groups = gather(lines)
            if #groups == 0 then
                say("Niente da suonare qui")
                return
            end
            if on_found then on_found() end
            player:close()
            refused = 0
            M.at.value = 0
            show(groups)
            local begun = false
            local function begin()
                if begun or ticket ~= opening then return end
                begun = true
                start(groups[1].songs[1])
            end
            learn(groups, ticket, begin)
            -- Un file dato suona subito; una cartella lenta (la rete) non si
            -- fa aspettare oltre.
            if groups[1].given then begin() else g.after(1.5, begin) end
        end,
    }
end

return M
