--[[
    Mod_Progresion.lua  -  SERVIDOR
    AzerothCore 3.3.5a + mod-ale (API compatible con Eluna)

    - Progresion por fases (8 fases) con bloqueo de instancias.
    - Ignora por completo las cuentas "rndbot*" (Playerbots).
    - Persistencia en characters.character_progresion_log
    - Comunicacion con el addon por SendAddonMessage (prefijo MOD_PROG)

    Comandos in-game:
      .progreso                 -> resumen en el chat + sincroniza el addon
      .progreso sync            -> solo sincroniza el addon (lo usa el addon)
      .progreso add <map> <dif> -> (solo GM) marca una instancia como completada
      .progreso reset           -> (solo GM) borra tu progreso
      .progreso status          -> estado del sistema (activado/desactivado)
      .progreso hello           -> lo envia el addon al entrar: marca que el jugador lo tiene (textos desde el addon)
      .progreso aventura progresion|libre -> elige el tipo de aventura (definitivo; GM puede cambiarlo / 'reset')
      .progreso on | off        -> (solo GM, o 'progreso on|off' desde la consola) activa/desactiva el mod
]]

------------------------------------------------------------------------
-- CONFIGURACION
------------------------------------------------------------------------
local CFG = {
    ENABLED       = true,       -- valor por defecto: true = mod activo, false = desactivado
                                --   (un GM/consola puede cambiarlo en caliente con ".progreso on|off"
                                --    y se guarda en la tabla mod_progresion_settings)
    RECORD_WHEN_DISABLED = true, -- si el mod esta desactivado, seguir registrando instancias completadas
    DEFAULT_MODE  = 0,          -- aventura asignada si el jugador sube de nivel sin elegir: 0 = libre, 1 = con progresion
    LEGACY_MODE   = 0,          -- aventura de los personajes que ya existian al instalar el mod (0 = libre, 1 = con progresion)
    NEW_CHAR_MAX_PLAYED = 120,  -- segundos de juego como maximo para considerar "nuevo" a un personaje sin registro
    DK_SKIP_VANILLA = true,     -- los Caballeros de la Muerte que eligen "con progresion" reciben todo Vanilla como completado
    PREFIX        = "MOD_PROG",
    TABLE         = "character_progresion_log",
    BOT_PREFIX    = "rndbot",   -- cuentas que empiezan por esto se ignoran (sin distinguir mayusculas)
    GM_BYPASS     = true,       -- los GM con modo GM activo pueden entrar a todo
    TELEPORT_MODE = "homebind", -- destino al bloquear: "homebind" (piedra de hogar) o "capital" (Ventormenta/Orgrimmar)
    ENFORCE_DELAY = 1500,       -- ms de espera antes de teletransportar fuera
    SYNC_DELAY    = 3000,       -- ms tras el login para enviar los datos al addon
}

-- Ids de eventos de ALE/Eluna (se fijan aqui por seguridad; coinciden con las constantes globales)
local PLAYER_EVENT_ON_CHARACTER_CREATE = 1
local PLAYER_EVENT_ON_CHARACTER_DELETE = 2
local PLAYER_EVENT_ON_LOGIN      = 3
local PLAYER_EVENT_ON_LOGOUT     = 4
local PLAYER_EVENT_ON_MAP_CHANGE = 28
local PLAYER_EVENT_ON_COMMAND    = 42
local PLAYER_EVENT_ON_LEVEL_CHANGE = 13
local PLAYER_EVENT_ON_ACHIEVEMENT_COMPLETE = 45
local CREATURE_EVENT_ON_DIED     = 4
local CHAT_MSG_WHISPER           = 7

------------------------------------------------------------------------
-- TABLA EN BASE DE DATOS
------------------------------------------------------------------------
CharDBQuery([[CREATE TABLE IF NOT EXISTS `character_progresion_log` (
  `guid` INT UNSIGNED NOT NULL,
  `map_id` INT UNSIGNED NOT NULL,
  `difficulty` TINYINT UNSIGNED NOT NULL DEFAULT 0,
  `completed_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`guid`, `map_id`, `difficulty`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])

CharDBQuery([[CREATE TABLE IF NOT EXISTS `mod_progresion_settings` (
  `k` VARCHAR(32) NOT NULL,
  `v` VARCHAR(64) NOT NULL,
  PRIMARY KEY (`k`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])

CharDBQuery([[CREATE TABLE IF NOT EXISTS `character_progresion_mode` (
  `guid` INT UNSIGNED NOT NULL,
  `mode` TINYINT NULL DEFAULT NULL,
  `start_level` TINYINT UNSIGNED NOT NULL DEFAULT 1,
  `source` VARCHAR(12) NOT NULL DEFAULT '',
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`guid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
-- mode: 1 = aventura con progresion, 0 = aventura libre, NULL = sin elegir
-- source: player (elegido por el jugador), auto (subio de nivel sin elegir), legacy (personaje previo al mod), gm

-- Limpieza al arrancar: filas de personajes que ya no existen (borrados). Evita que un personaje nuevo
-- que reutilice el GUID de uno borrado herede su eleccion y su progreso.
CharDBQuery("DELETE FROM character_progresion_mode WHERE guid NOT IN (SELECT guid FROM characters)")
CharDBQuery("DELETE FROM character_progresion_log  WHERE guid NOT IN (SELECT guid FROM characters)")

-- Estado habilitado/deshabilitado (el valor guardado en BD tiene prioridad sobre CFG.ENABLED)
local ENABLED = CFG.ENABLED
do
    local q = CharDBQuery("SELECT v FROM mod_progresion_settings WHERE k = 'enabled'")
    if q then ENABLED = (q:GetString(0) == "1") end
end

------------------------------------------------------------------------
-- DATOS: INSTANCIAS (mapId, expansion 1=Vanilla 2=TBC 3=WotLK, tipo, nombre, jefes finales)
-- Los jefes de dificultad heroica/25 se resuelven solos leyendo difficulty_entry_X de la BD.
------------------------------------------------------------------------
local INSTANCES = {}
local function inst(map, exp, kind, name, bosses)
    INSTANCES[map] = { map = map, exp = exp, kind = kind, name = name, bosses = bosses }
end

-- VANILLA - Mazmorras
inst(389, 1, "dungeon", "Ragefire Chasm",          { 11519 })  -- Bazzalan
inst(43,  1, "dungeon", "Wailing Caverns",         { 3654 })   -- Mutanus
inst(36,  1, "dungeon", "The Deadmines",           { 639 })    -- VanCleef
inst(33,  1, "dungeon", "Shadowfang Keep",         { 4275 })   -- Arugal
inst(48,  1, "dungeon", "Blackfathom Deeps",       { 4829 })   -- Aku'mai
inst(34,  1, "dungeon", "The Stockade",            { 1716 })   -- Bazil Thredd
inst(90,  1, "dungeon", "Gnomeregan",              { 7800 })   -- Thermaplugg
inst(47,  1, "dungeon", "Razorfen Kraul",          { 4421 })   -- Charlga
inst(189, 1, "dungeon", "Scarlet Monastery",       { 3977 })   -- Whitemane (Catedral)
inst(129, 1, "dungeon", "Razorfen Downs",          { 7358 })   -- Amnennar
inst(70,  1, "dungeon", "Uldaman",                 { 2748 })   -- Archaedas
inst(209, 1, "dungeon", "Zul'Farrak",              { 7267 })   -- Ukorz
inst(349, 1, "dungeon", "Maraudon",                { 12201 })  -- Theradras
inst(109, 1, "dungeon", "Sunken Temple",           { 5709 })   -- Shade of Eranikus
inst(230, 1, "dungeon", "Blackrock Depths",        { 9019 })   -- Emperador Thaurissan
inst(229, 1, "dungeon", "Blackrock Spire",         { 10363 })  -- Drakkisath (LBRS+UBRS = mismo mapa)
inst(429, 1, "dungeon", "Dire Maul",               { 11501, 11486, 11496 }) -- Gordok / Tortheldrin / Immol'thar
inst(289, 1, "dungeon", "Scholomance",             { 1853 })   -- Gandling
inst(329, 1, "dungeon", "Stratholme",              { 10440 })  -- Rivendare

-- VANILLA - Bandas
inst(409, 1, "raid", "Molten Core",                { 11502 })  -- Ragnaros
inst(469, 1, "raid", "Blackwing Lair",             { 11583 })  -- Nefarian
inst(309, 1, "raid", "Zul'Gurub",                  { 14834 })  -- Hakkar
inst(509, 1, "raid", "Ruins of Ahn'Qiraj",         { 15339 })  -- Ossirian
inst(531, 1, "raid", "Temple of Ahn'Qiraj",        { 15727 })  -- C'Thun

-- TBC - Mazmorras (Normal y Heroico)
inst(543, 2, "dungeon", "Hellfire Ramparts",       { 17536 })  -- Nazan
inst(542, 2, "dungeon", "The Blood Furnace",       { 17377 })  -- Keli'dan
inst(547, 2, "dungeon", "The Slave Pens",          { 17942 })  -- Quagmirran
inst(546, 2, "dungeon", "The Underbog",            { 17882 })  -- Black Stalker
inst(557, 2, "dungeon", "Mana-Tombs",              { 18344 })  -- Shaffar
inst(558, 2, "dungeon", "Auchenai Crypts",         { 18373 })  -- Maladaar
inst(560, 2, "dungeon", "Old Hillsbrad Foothills", { 18096 })  -- Epoch Hunter
inst(556, 2, "dungeon", "Sethekk Halls",           { 18473 })  -- Talon King Ikiss
inst(555, 2, "dungeon", "Shadow Labyrinth",        { 18708 })  -- Murmur
inst(545, 2, "dungeon", "The Steamvault",          { 17798 })  -- Kalithresh
inst(540, 2, "dungeon", "The Shattered Halls",     { 16808 })  -- Kargath
inst(554, 2, "dungeon", "The Mechanar",            { 19220 })  -- Pathaleon
inst(553, 2, "dungeon", "The Botanica",            { 17977 })  -- Warp Splinter
inst(552, 2, "dungeon", "The Arcatraz",            { 20912 })  -- Skyriss
inst(269, 2, "dungeon", "The Black Morass",        { 17881 })  -- Aeonus
inst(585, 2, "dungeon", "Magisters' Terrace",      { 24664 })  -- Kael'thas

-- TBC - Bandas
inst(532, 2, "raid", "Karazhan",                   { 15690 })  -- Malchezaar
inst(565, 2, "raid", "Gruul's Lair",               { 19044 })  -- Gruul
inst(544, 2, "raid", "Magtheridon's Lair",         { 17257 })  -- Magtheridon
inst(548, 2, "raid", "Serpentshrine Cavern",       { 21212 })  -- Lady Vashj
inst(550, 2, "raid", "Tempest Keep",               { 19622 })  -- Kael'thas
inst(534, 2, "raid", "Hyjal Summit",               { 17968 })  -- Archimonde
inst(564, 2, "raid", "Black Temple",               { 22917 })  -- Illidan
inst(580, 2, "raid", "Sunwell Plateau",            { 25315 })  -- Kil'jaeden

-- WotLK - Mazmorras (Normal y Heroico)
inst(574, 3, "dungeon", "Utgarde Keep",            { 23954 })  -- Ingvar
inst(576, 3, "dungeon", "The Nexus",               { 26723 })  -- Keristrasza
inst(601, 3, "dungeon", "Azjol-Nerub",             { 29120 })  -- Anub'arak
inst(619, 3, "dungeon", "Ahn'kahet",               { 29311 })  -- Herald Volazj
inst(600, 3, "dungeon", "Drak'Tharon Keep",        { 26632 })  -- Tharon'ja
inst(608, 3, "dungeon", "The Violet Hold",         { 31134 })  -- Cyanigosa
inst(604, 3, "dungeon", "Gundrak",                 { 29306 })  -- Gal'darah
inst(599, 3, "dungeon", "Halls of Stone",          { 27978 })  -- Sjonnir
inst(602, 3, "dungeon", "Halls of Lightning",      { 28923 })  -- Loken
inst(578, 3, "dungeon", "The Oculus",              { 27656 })  -- Eregos
inst(575, 3, "dungeon", "Utgarde Pinnacle",        { 26861 })  -- Ymiron
inst(595, 3, "dungeon", "The Culling of Stratholme", { 26533 })-- Mal'Ganis
inst(650, 3, "dungeon", "Trial of the Champion",   { 35451 })  -- Black Knight
inst(632, 3, "dungeon", "The Forge of Souls",      { 36502 })  -- Devourer of Souls
inst(658, 3, "dungeon", "Pit of Saron",            { 36658 })  -- Tyrannus
inst(668, 3, "dungeon", "Halls of Reflection",     {})  -- se registra por LOGRO (ver ACHIEVEMENTS)

-- WotLK - Bandas
inst(533, 3, "raid", "Naxxramas",                  { 15990 })  -- Kel'Thuzad
inst(615, 3, "raid", "Obsidian Sanctum",           { 28860 })  -- Sartharion
inst(616, 3, "raid", "The Eye of Eternity",        { 28859 })  -- Malygos
inst(603, 3, "raid", "Ulduar",                     { 33288 })  -- Yogg-Saron
inst(649, 3, "raid", "Trial of the Crusader",      { 34564 })  -- Anub'arak
inst(249, 3, "raid", "Onyxia's Lair",              { 10184 })  -- Onyxia
inst(631, 3, "raid", "Icecrown Citadel",           { 36597 })  -- Lich King
inst(724, 3, "raid", "The Ruby Sanctum",           { 39863 })  -- Halion

------------------------------------------------------------------------
-- DATOS: FASES
-- La fase N se desbloquea al completar TODO el contenido de la fase N-1.
------------------------------------------------------------------------
local PHASES = {
    { name = "Vanilla - Mazmorras",          exp = 1, kind = "dungeon", diff = 0 }, -- 1
    { name = "Vanilla - Bandas",             exp = 1, kind = "raid" },              -- 2
    { name = "TBC - Mazmorras Normal",       exp = 2, kind = "dungeon", diff = 0 }, -- 3
    { name = "TBC - Mazmorras Heroico",      exp = 2, kind = "dungeon", diff = 1 }, -- 4
    { name = "TBC - Bandas",                 exp = 2, kind = "raid" },              -- 5
    { name = "WotLK - Mazmorras Normal",     exp = 3, kind = "dungeon", diff = 0 }, -- 6
    { name = "WotLK - Mazmorras Heroico",    exp = 3, kind = "dungeon", diff = 1 }, -- 7
    { name = "WotLK - Bandas",               exp = 3, kind = "raid" },              -- 8
}

local PHASE_MAPS = {}
for p, ph in ipairs(PHASES) do
    PHASE_MAPS[p] = {}
    for mapId, i in pairs(INSTANCES) do
        if i.exp == ph.exp and i.kind == ph.kind then
            table.insert(PHASE_MAPS[p], mapId)
        end
    end
    table.sort(PHASE_MAPS[p])
end

------------------------------------------------------------------------
-- UTILIDADES
------------------------------------------------------------------------
local CACHE = {}  -- guid -> { ["map:dif"] = true }

local function isBot(player)
    local ok, acc = pcall(function() return player:GetAccountName() end)
    if not ok or not acc then return false end
    return string.lower(acc):sub(1, #CFG.BOT_PREFIX) == CFG.BOT_PREFIX
end

local function getSet(player)
    local guid = player:GetGUIDLow()
    local set = CACHE[guid]
    if set then return set end
    set = {}
    local q = CharDBQuery("SELECT map_id, difficulty FROM " .. CFG.TABLE .. " WHERE guid = " .. guid)
    if q then
        repeat
            set[q:GetUInt32(0) .. ":" .. q:GetUInt32(1)] = true
        until not q:NextRow()
    end
    CACHE[guid] = set
    return set
end

local function isDone(set, mapId, kind, diff)
    if kind == "raid" then
        for d = 0, 3 do
            if set[mapId .. ":" .. d] then return true end
        end
        return false
    end
    return set[mapId .. ":" .. diff] == true
end

local function missingInPhase(set, p)
    local ph, n = PHASES[p], 0
    for _, mapId in ipairs(PHASE_MAPS[p]) do
        if not isDone(set, mapId, INSTANCES[mapId].kind, ph.diff or 0) then n = n + 1 end
    end
    return n
end

-- Devuelve 1..8, o 9 si ha completado todo
local function currentPhase(set)
    local p = 1
    while p <= #PHASES and missingInPhase(set, p) == 0 do p = p + 1 end
    return p
end

local function requiredPhase(i, diff)
    for p, ph in ipairs(PHASES) do
        if ph.exp == i.exp and ph.kind == i.kind then
            if i.kind == "raid" or i.exp == 1 or ph.diff == math.min(diff, 1) then
                return p
            end
        end
    end
    return 1
end

local function mapDifficulty(map)
    local ok, d = pcall(function() return map:GetDifficulty() end)
    if ok and type(d) == "number" then return d end
    return 0
end

local function diffLabel(i, diff)
    if i.kind == "raid" then
        if i.exp == 3 then
            return ({ [0] = "10 Normal", [1] = "25 Normal", [2] = "10 Heroico", [3] = "25 Heroico" })[diff] or ""
        end
        return ""
    end
    if i.exp == 1 then return "" end
    return diff == 1 and "Heroico" or "Normal"
end

local function sendAddon(player, msg)
    player:SendAddonMessage(CFG.PREFIX, msg, CHAT_MSG_WHISPER, player)
end

------------------------------------------------------------------------
-- MENSAJES AL JUGADOR
-- El servidor no sabe en que idioma juega cada uno, asi que los textos los pone el ADDON (es/en).
--  * notify(player, codigo, ...): envia "MSG|codigo|args" al addon. Si el jugador NO tiene el addon
--    (no ha enviado ".progreso hello"), recibe ademas el texto en espanol de FALLBACK[codigo].
--  * chat(player, texto): solo texto en espanol, para avisos que el addon ya muestra por su cuenta
--    (DONE, MODE, STATUS) y que solo hacen falta a quien no lo tiene.
------------------------------------------------------------------------
local HAS_ADDON = {}   -- guid -> true cuando el addon se ha identificado
local FALLBACK  = {}   -- codigo -> function(player, ...) con el texto en espanol

local function hasAddon(player) return HAS_ADDON[player:GetGUIDLow()] == true end

local function chat(player, text)
    if not hasAddon(player) then player:SendBroadcastMessage(text) end
end

local function notify(player, code, ...)
    if isBot(player) then return end
    local parts = { "MSG", code }
    for _, a in ipairs({ ... }) do parts[#parts + 1] = tostring(a) end
    sendAddon(player, table.concat(parts, "|"))
    if not hasAddon(player) then
        local fb = FALLBACK[code]
        if fb then fb(player, ...) end
    end
end

------------------------------------------------------------------------
-- TIPO DE AVENTURA POR PERSONAJE  (1 = con progresion, 0 = libre, nil = sin elegir)
------------------------------------------------------------------------
local MODE = {}   -- guid -> { mode = 0|1|nil, start = nivel inicial, source = "player|auto|legacy|gm" }

-- Borra TODO rastro de un GUID (eleccion + progreso) y vacia las caches
local function purgeGuid(guid)
    guid = tonumber(guid)
    if not guid then return end
    CharDBExecute("DELETE FROM character_progresion_mode WHERE guid = " .. guid)
    CharDBExecute("DELETE FROM " .. CFG.TABLE .. " WHERE guid = " .. guid)
    CACHE[guid] = nil
    MODE[guid]  = nil
end

local function getModeRow(player)
    local guid = player:GetGUIDLow()
    local row = MODE[guid]
    if row then return row end
    local q = CharDBQuery("SELECT mode, start_level, source FROM character_progresion_mode WHERE guid = " .. guid)
    if q then
        row = { start = q:GetUInt32(1), source = q:GetString(2) }
        if not q:IsNull(0) then row.mode = q:GetUInt32(0) end
        MODE[guid] = row
    end
    return row
end

local function saveMode(player, mode, source, start)
    local guid = player:GetGUIDLow()
    local row = MODE[guid] or {}
    row.mode   = mode
    row.source = source or row.source or ""
    row.start  = start or row.start or player:GetLevel()
    MODE[guid] = row
    CharDBExecute(string.format(
        "REPLACE INTO character_progresion_mode (guid, mode, start_level, source) VALUES (%d, %s, %d, '%s')",
        guid, mode == nil and "NULL" or tostring(mode), row.start, row.source))
    return row
end

-- Crea la fila si no existe: personaje nuevo (sin elegir) o previo al mod (LEGACY_MODE)
local function ensureModeRow(player)
    local row = getModeRow(player)
    if row then return row end
    local ok, t = pcall(function() return player:GetTotalPlayedTime() end)
    local played = (ok and type(t) == "number") and t or 999999
    if played <= CFG.NEW_CHAR_MAX_PLAYED then
        return saveMode(player, nil, "", player:GetLevel())
    end
    return saveMode(player, CFG.LEGACY_MODE, "legacy", player:GetLevel())
end

local function notifyMode(player, isNew)
    local row = getModeRow(player)
    if row and row.mode ~= nil then
        sendAddon(player, "MODE|" .. row.mode .. "|" .. (row.source or "") .. (isNew and "|1" or ""))
    elseif ENABLED then
        sendAddon(player, "MODE|ASK")
    else
        sendAddon(player, "MODE|?")
    end
end

-- Caballero de la Muerte (clase 6) que elige "con progresion": se marca todo Vanilla como completado
local function grantClassHeadStart(player)
    if not CFG.DK_SKIP_VANILLA then return end
    local ok, class = pcall(function() return player:GetClass() end)
    if not ok or class ~= 6 then return end
    local set  = getSet(player)
    local guid = player:GetGUIDLow()
    local n = 0
    for mapId, i in pairs(INSTANCES) do
        if i.exp == 1 then
            local key = mapId .. ":0"
            if not set[key] then
                set[key] = true
                CharDBExecute(string.format(
                    "INSERT IGNORE INTO %s (guid, map_id, difficulty) VALUES (%d, %d, 0)", CFG.TABLE, guid, mapId))
                n = n + 1
            end
        end
    end
    if n > 0 then
        notify(player, "dk_head")
    end
end

local function setMode(player, mode, source)
    saveMode(player, mode, source)
    if mode == 1 then grantClassHeadStart(player) end
    notifyMode(player, true)
    if mode == 1 then
        chat(player, "|cff00ff00[Progresión] Aventura elegida: CON progresión.|r")
    else
        chat(player, "|cff66ccff[Progresión] Aventura elegida: LIBRE (sin progresión).|r")
    end
end

-- Sube de nivel sin haber elegido -> se asigna DEFAULT_MODE y se guarda
local function applyDefault(player)
    saveMode(player, CFG.DEFAULT_MODE, "auto")
    notifyMode(player, true)
    if CFG.DEFAULT_MODE == 1 then
        chat(player, "|cffffd100[Progresión] Has subido de nivel sin elegir: se te ha asignado Aventura CON progresión.|r")
    else
        chat(player, "|cffffd100[Progresión] Has subido de nivel sin elegir: se te ha asignado Aventura LIBRE (sin progresión).|r")
    end
end

local function syncAll(player)
    local set = getSet(player)
    local keys = {}
    for k in pairs(set) do keys[#keys + 1] = k end
    table.sort(keys)
    sendAddon(player, "STATUS|" .. (ENABLED and "1" or "0"))
    local mrow = getModeRow(player)
    if mrow and mrow.mode ~= nil then
        sendAddon(player, "MODE|" .. mrow.mode .. "|" .. (mrow.source or ""))
    elseif mrow and ENABLED then
        sendAddon(player, "MODE|ASK")
    else
        sendAddon(player, "MODE|?")
    end
    sendAddon(player, "SYNC_START")
    local chunk = ""
    for _, k in ipairs(keys) do
        if #chunk + #k + 1 > 200 then
            sendAddon(player, "SYNC_DATA|" .. chunk)
            chunk = ""
        end
        chunk = (chunk == "") and k or (chunk .. "," .. k)
    end
    if chunk ~= "" then sendAddon(player, "SYNC_DATA|" .. chunk) end
    sendAddon(player, "SYNC_END|" .. currentPhase(set))
end

-- IMPORTANTE: Player:TeleportTo(nombre) recibe el NOMBRE de una ubicacion de la tabla game_tele,
-- NO mapa y coordenadas. Para mapa + coordenadas se usa Player:Teleport(mapId, x, y, z, o).
local CAPITALS = {
    [0] = { 0, -8913.23, 554.633, 93.7944, 0 },    -- Alianza: Ventormenta
    [1] = { 1, 1629.36, -4373.39, 31.2564, 0 },    -- Horda: Orgrimmar
}

local function teleportHome(player)
    local dest
    if CFG.TELEPORT_MODE == "homebind" then
        local q = CharDBQuery("SELECT mapId, posX, posY, posZ FROM character_homebind WHERE guid = " .. player:GetGUIDLow())
        if q then
            local map = q:GetUInt32(0)
            -- 609 = Ebon Hold (zona inicial del Caballero de la Muerte): no es un destino seguro
            if map ~= 609 then
                dest = { map, q:GetFloat(1), q:GetFloat(2), q:GetFloat(3), 0 }
            end
        end
    end
    dest = dest or CAPITALS[player:GetTeam()] or CAPITALS[0]
    player:Teleport(dest[1], dest[2], dest[3], dest[4], dest[5])
end

------------------------------------------------------------------------
-- BLOQUEO DE ENTRADA
------------------------------------------------------------------------
local function enforce(player)
    if not player or not player:IsInWorld() then return end
    if not ENABLED then return end
    local erow = getModeRow(player)
    if not erow or erow.mode ~= 1 then return end
    if isBot(player) then return end
    if CFG.GM_BYPASS and player:IsGM() then return end

    local map = player:GetMap()
    if not map then return end
    local i = INSTANCES[map:GetMapId()]
    if not i then return end

    local diff = mapDifficulty(map)
    local req  = requiredPhase(i, diff)
    local set  = getSet(player)
    local cur  = currentPhase(set)
    if cur >= req then return end

    notify(player, "blocked", map:GetMapId(), diff, req, cur, missingInPhase(set, cur))
    teleportHome(player)
end

local function enforceLater(player)
    if isBot(player) then return end
    player:RegisterEvent(function(eventId, delay, repeats, p) enforce(p) end, CFG.ENFORCE_DELAY, 1)
end

------------------------------------------------------------------------
-- REGISTRO DE COMPLETADO
------------------------------------------------------------------------
local function markCompleted(player, mapId, diff)
    local i = INSTANCES[mapId]
    if not i or isBot(player) then return false end
    if not ENABLED and not CFG.RECORD_WHEN_DISABLED then return false end

    if i.kind == "dungeon" then
        diff = (i.exp == 1) and 0 or math.min(diff, 1)
    else
        diff = math.max(0, math.min(diff, 3))
    end

    local set = getSet(player)
    local key = mapId .. ":" .. diff
    if set[key] then return false end

    local before = currentPhase(set)
    set[key] = true
    CharDBExecute(string.format(
        "INSERT IGNORE INTO %s (guid, map_id, difficulty) VALUES (%d, %d, %d)",
        CFG.TABLE, player:GetGUIDLow(), mapId, diff))
    local after = currentPhase(set)

    local lbl = diffLabel(i, diff)
    chat(player, string.format("|cff00ff00[Progresión] Instancia completada: %s%s|r",
        i.name, lbl ~= "" and (" (" .. lbl .. ")") or ""))
    sendAddon(player, "DONE|" .. key .. "|" .. after)

    if after > before then
        if after > #PHASES then
            chat(player, "|cffffd100[Progresión] ¡Has completado TODA la progresión!|r")
        else
            chat(player, string.format(
                "|cffffd100[Progresión] ¡Fase %d desbloqueada: %s!|r", after, PHASES[after].name))
        end
    end
    return true
end

------------------------------------------------------------------------
-- INSTANCIAS REGISTRADAS POR LOGRO
-- [mapId] = { [dificultad] = idLogro }. Se comprueban con Player:HasAchieved() al loguear,
-- al cambiar de mapa, al sincronizar y cuando el servidor notifica un logro completado.
------------------------------------------------------------------------
local ACHIEVEMENTS = {
    [668] = { [0] = 4518,   -- The Halls of Reflection
              [1] = 4521 }, -- Heroic: The Halls of Reflection
}

local function checkAchievements(player)
    if isBot(player) then return end
    for mapId, byDiff in pairs(ACHIEVEMENTS) do
        for diff, achId in pairs(byDiff) do
            local ok, has = pcall(function() return player:HasAchieved(achId) end)
            if ok and has then markCompleted(player, mapId, diff) end  -- ignora lo ya marcado
        end
    end
end

local BOSS = {}  -- entry -> mapId

local function onBossDied(event, creature, killer)
    local mapId = BOSS[creature:GetEntry()]
    if not mapId or creature:GetMapId() ~= mapId then return end

    local map  = creature:GetMap()
    local diff = mapDifficulty(map)
    local instId = creature:GetInstanceId()

    -- Jugador que mato (o dueno de la mascota)
    local killerPlayer
    if killer then
        killerPlayer = killer:ToPlayer()
        if not killerPlayer then
            local owner = killer:GetOwner()
            if owner then killerPlayer = owner:ToPlayer() end
        end
    end

    local targets, seen = {}, {}
    local function add(p)
        if p and not seen[p:GetGUIDLow()] and p:GetMapId() == mapId and p:GetInstanceId() == instId then
            seen[p:GetGUIDLow()] = true
            targets[#targets + 1] = p
        end
    end

    if killerPlayer then
        add(killerPlayer)
        local g = killerPlayer:GetGroup()
        if g then
            for _, m in pairs(g:GetMembers()) do add(m) end
        end
    end
    if #targets == 0 then
        for _, p in pairs(map:GetPlayers()) do add(p) end
    end

    for _, p in ipairs(targets) do
        if not isBot(p) then markCompleted(p, mapId, diff) end
    end
end

local function registerBosses()
    local want = {}
    for mapId, i in pairs(INSTANCES) do
        for _, e in ipairs(i.bosses) do
            BOSS[e] = mapId
            want[#want + 1] = e
        end
    end
    -- Anadir las entradas de dificultad heroica / 25 jugadores
    local q = WorldDBQuery("SELECT entry, difficulty_entry_1, difficulty_entry_2, difficulty_entry_3 " ..
                           "FROM creature_template WHERE entry IN (" .. table.concat(want, ",") .. ")")
    if q then
        repeat
            local base = q:GetUInt32(0)
            for c = 1, 3 do
                local d = q:GetUInt32(c)
                if d and d > 0 then BOSS[d] = BOSS[base] end
            end
        until not q:NextRow()
    end
    local n = 0
    for entry in pairs(BOSS) do
        RegisterCreatureEvent(entry, CREATURE_EVENT_ON_DIED, onBossDied)
        n = n + 1
    end
    print("[Mod_Progresion] " .. n .. " entradas de jefes finales registradas.")
end

------------------------------------------------------------------------
-- EVENTOS DE JUGADOR
------------------------------------------------------------------------
local function onLogin(event, player)
    if isBot(player) then return end
    getSet(player)
    local row = ensureModeRow(player)
    if ENABLED and row.mode == nil and player:GetLevel() > row.start then applyDefault(player) end
    checkAchievements(player)
    player:RegisterEvent(function(eventId, delay, repeats, p) syncAll(p) end, CFG.SYNC_DELAY, 1)
    enforceLater(player)
end

-- Personaje borrado: se elimina su eleccion y su progreso
local function onCharacterDelete(event, guid)
    purgeGuid(guid)
end

-- Personaje recien creado: red de seguridad por si el GUID reutilizado aun tuviera filas antiguas
local function onCharacterCreate(event, player)
    if not player or isBot(player) then return end
    purgeGuid(player:GetGUIDLow())
end

local function onLogout(event, player)
    CACHE[player:GetGUIDLow()] = nil
    MODE[player:GetGUIDLow()] = nil
    HAS_ADDON[player:GetGUIDLow()] = nil
end

local function onMapChange(event, player)
    checkAchievements(player)
    enforceLater(player)
end

local function isAdmin(player)
    local ok, rank = pcall(function() return player:GetGMRank() end)
    if ok and type(rank) == "number" then return rank >= 2 end
    return player:IsGM()
end

local function broadcastStatus()
    local ok, list = pcall(GetPlayersInWorld)
    if not ok or type(list) ~= "table" then return end
    for _, p in pairs(list) do
        if not isBot(p) then
            sendAddon(p, "STATUS|" .. (ENABLED and "1" or "0"))
            notify(p, ENABLED and "sys_on" or "sys_off")
        end
    end
end

local function setEnabled(value)
    ENABLED = value and true or false
    CharDBExecute(string.format("REPLACE INTO mod_progresion_settings (k, v) VALUES ('enabled', '%s')",
        ENABLED and "1" or "0"))
    broadcastStatus()
    print("[Mod_Progresion] Sistema " .. (ENABLED and "ACTIVADO" or "DESACTIVADO"))
end

local function summary(player)
    local set = getSet(player)
    local cur = currentPhase(set)
    if not ENABLED then
        player:SendBroadcastMessage("|cffff8000[Progresión] El mod está DESACTIVADO: no hay restricciones de entrada.|r")
    end
    local srow = getModeRow(player)
    local label = (srow and srow.mode == 1) and "CON progresión" or ((srow and srow.mode == 0) and "LIBRE (sin progresión)" or "sin elegir")
    player:SendBroadcastMessage("[Progresión] Tipo de aventura: " .. label)
    if cur > #PHASES then
        player:SendBroadcastMessage("|cffffd100[Progresión] Has completado TODAS las fases.|r")
    else
        player:SendBroadcastMessage(string.format("|cffffd100[Progresión] Fase actual: %d - %s|r", cur, PHASES[cur].name))
    end
    for p, ph in ipairs(PHASES) do
        local total = #PHASE_MAPS[p]
        local done  = total - missingInPhase(set, p)
        local color = (done == total) and "|cff00ff00" or ((p <= cur) and "|cffffffff" or "|cff808080")
        player:SendBroadcastMessage(string.format("%s  Fase %d - %s: %d/%d|r", color, p, ph.name, done, total))
    end
end

-- Textos en espanol para jugadores SIN addon (los codigos son los mismos que traduce el addon)
FALLBACK.dk_head = function(p)
    p:SendBroadcastMessage("|cffffd100[Progresión] Como Caballero de la Muerte, todo el contenido de Vanilla se ha marcado como completado.|r")
end
FALLBACK.blocked = function(p, mapId, diff, req, cur, missing)
    local i = INSTANCES[mapId]
    local lbl = diffLabel(i, diff)
    p:SendBroadcastMessage(string.format(
        "|cffff0000[Progresión] No puedes entrar a %s%s. Requiere la Fase %d (%s). " ..
        "Tu fase actual es la %d (%s): te faltan %d por completar.|r",
        i.name, lbl ~= "" and (" (" .. lbl .. ")") or "", req, PHASES[req].name, cur, PHASES[cur].name, missing))
    p:SendAreaTriggerMessage("|cffff0000Instancia bloqueada: completa la Fase " .. cur .. " primero.|r")
end
FALLBACK.sys_on  = function(p) p:SendBroadcastMessage("|cff00ff00[Progresión] El sistema de progresión ha sido ACTIVADO.|r") end
FALLBACK.sys_off = function(p) p:SendBroadcastMessage("|cffff8000[Progresión] El sistema de progresión ha sido DESACTIVADO: ya no hay restricciones de entrada.|r") end
FALLBACK.summary = function(p) summary(p) end
FALLBACK.status  = function(p, on)
    p:SendBroadcastMessage("[Progresión] Estado del sistema: " .. (on == 1 and "|cff00ff00ACTIVADO|r" or "|cffff8000DESACTIVADO|r"))
end
FALLBACK.choose_disabled = function(p) p:SendBroadcastMessage("|cffff8000[Progresión] El sistema está desactivado: no hace falta elegir aventura.|r") end
FALLBACK.choose_locked   = function(p) p:SendBroadcastMessage("|cffff0000[Progresión] Tu aventura ya está elegida y no se puede cambiar. Contacta con un GM.|r") end
FALLBACK.gm_only    = function(p) p:SendBroadcastMessage("|cffff0000Solo para GM.|r") end
FALLBACK.mode_reset = function(p) p:SendBroadcastMessage("[Progresión] Elección de aventura reiniciada.") end
FALLBACK.mode_info  = function(p, mode)
    local label = (mode == 1) and "CON progresión" or ((mode == 0) and "LIBRE (sin progresión)" or "sin elegir")
    p:SendBroadcastMessage("[Progresión] Tipo de aventura: " .. label .. " (uso: .progreso aventura progresion o libre)")
end
FALLBACK.add_usage  = function(p) p:SendBroadcastMessage("Uso: .progreso add <mapId> [dificultad]") end
FALLBACK.reset_done = function(p) p:SendBroadcastMessage("[Progresión] Progreso reiniciado.") end
FALLBACK.usage      = function(p) p:SendBroadcastMessage("Uso: .progreso [sync / status / aventura progresion o libre / on / off / add <mapId> [dif] / reset]") end

local function onCommand(event, player, command)
    local cmd, rest = string.lower(command or ""):match("^(%S+)%s*(.*)$")
    if cmd ~= "progreso" then return end

    -- Consola del servidor (player == nil): on / off / estado
    if not player then
        if rest == "on" then
            setEnabled(true)
        elseif rest == "off" then
            setEnabled(false)
        else
            print("[Mod_Progresion] Estado: " .. (ENABLED and "ACTIVADO" or "DESACTIVADO") .. "  |  uso: progreso on | progreso off")
        end
        return false
    end

    if isBot(player) then return false end

    if rest == "sync" then
        checkAchievements(player)
        syncAll(player)
    elseif rest == "" then
        checkAchievements(player)
        syncAll(player)
        notify(player, "summary")
    elseif rest == "hello" then
        HAS_ADDON[player:GetGUIDLow()] = true   -- el addon se identifica: ya no hace falta el texto en espanol
    elseif rest == "status" then
        notify(player, "status", ENABLED and 1 or 0)
    elseif rest:match("^aventura") then
        local arg = rest:match("^aventura%s+(%S+)")
        local row = getModeRow(player) or ensureModeRow(player)
        if arg == "progresion" or arg == "libre" then
            if not ENABLED then
                notify(player, "choose_disabled")
            elseif row.mode ~= nil and not isAdmin(player) then
                notify(player, "choose_locked")
            else
                setMode(player, arg == "progresion" and 1 or 0, row.mode ~= nil and "gm" or "player")
                syncAll(player)
            end
        elseif arg == "reset" then
            if not isAdmin(player) then
                notify(player, "gm_only")
            else
                saveMode(player, nil, "", player:GetLevel())
                notifyMode(player, true)
                notify(player, "mode_reset")
            end
        else
            notify(player, "mode_info", row.mode == nil and "n" or row.mode)
        end
    elseif rest == "on" or rest == "off" then
        if not isAdmin(player) then
            notify(player, "gm_only")
        else
            setEnabled(rest == "on")
        end
    elseif rest:match("^add") then
        if not isAdmin(player) then
            notify(player, "gm_only")
        else
            local m, d = rest:match("^add%s+(%d+)%s*(%d*)")
            m, d = tonumber(m), tonumber(d) or 0
            if m and INSTANCES[m] then
                markCompleted(player, m, d)
            else
                notify(player, "add_usage")
            end
        end
    elseif rest == "reset" then
        if not isAdmin(player) then
            notify(player, "gm_only")
        else
            CharDBExecute("DELETE FROM " .. CFG.TABLE .. " WHERE guid = " .. player:GetGUIDLow())
            CACHE[player:GetGUIDLow()] = {}
            notify(player, "reset_done")
            syncAll(player)
        end
    else
        notify(player, "usage")
    end
    return false -- comando consumido
end

local function onAchievement(event, player)
    pcall(function()
        if player and not isBot(player) then checkAchievements(player) end
    end)
end

local function onLevelChange(event, player, oldLevel)
    if isBot(player) or not ENABLED then return end
    local row = getModeRow(player)
    if row and row.mode == nil and player:GetLevel() > row.start then applyDefault(player) end
end

------------------------------------------------------------------------
-- REGISTRO
------------------------------------------------------------------------
RegisterPlayerEvent(PLAYER_EVENT_ON_LOGIN,      onLogin)
RegisterPlayerEvent(PLAYER_EVENT_ON_LOGOUT,     onLogout)
RegisterPlayerEvent(PLAYER_EVENT_ON_CHARACTER_DELETE, onCharacterDelete)
RegisterPlayerEvent(PLAYER_EVENT_ON_CHARACTER_CREATE, onCharacterCreate)
RegisterPlayerEvent(PLAYER_EVENT_ON_MAP_CHANGE, onMapChange)
RegisterPlayerEvent(PLAYER_EVENT_ON_COMMAND,    onCommand)
RegisterPlayerEvent(PLAYER_EVENT_ON_LEVEL_CHANGE, onLevelChange)
pcall(RegisterPlayerEvent, PLAYER_EVENT_ON_ACHIEVEMENT_COMPLETE, onAchievement)  -- si el hook no existe, quedan los demas puntos de comprobacion
registerBosses()

print("[Mod_Progresion] Script cargado.")
