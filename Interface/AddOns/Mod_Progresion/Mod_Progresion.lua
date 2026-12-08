--[[
    Mod_Progresion  -  ADDON DE CLIENTE (WoW 3.3.5a, Interface 30300)
    Escucha el prefijo "MOD_PROG" (CHAT_MSG_ADDON) enviado por el servidor y
    muestra el progreso por fases. Abre la ventana con /progreso o con el boton del minimapa.

    Protocolo (servidor -> cliente), campos separados por "|":
        SYNC_START
        SYNC_DATA|mapId:dif,mapId:dif,...
        SYNC_END|faseActual
        DONE|mapId:dif|faseActual
]]

local ADDON_NAME = "Mod_Progresion"
local PREFIX     = "MOD_PROG"

local db            -- SavedVariablesPerCharacter (ModProgresionDB)
local synced        = false
local buffer        -- conjunto temporal durante una sincronizacion
local MP            = {}

------------------------------------------------------------------------
-- DATOS
------------------------------------------------------------------------
local INST = {}
local function add(map, exp, kind, es, en)
    INST[#INST + 1] = { map = map, exp = exp, kind = kind, es = es, en = en }
end

-- VANILLA - Mazmorras
add(389, 1, "d", "Sima Ígnea",                       "Ragefire Chasm")
add(43,  1, "d", "Cuevas de los Lamentos",           "Wailing Caverns")
add(36,  1, "d", "Las Minas de la Muerte",           "The Deadmines")
add(33,  1, "d", "Castillo de Colmillo Oscuro",      "Shadowfang Keep")
add(48,  1, "d", "Profundidades de Brazanegra",      "Blackfathom Deeps")
add(34,  1, "d", "Las Mazmorras",                    "The Stockade")
add(90,  1, "d", "Gnomeregan",                       "Gnomeregan")
add(47,  1, "d", "Horado Rajacieno",                 "Razorfen Kraul")
add(189, 1, "d", "Monasterio Escarlata",             "Scarlet Monastery")
add(129, 1, "d", "Zahúrda Rajacieno",                "Razorfen Downs")
add(70,  1, "d", "Uldaman",                          "Uldaman")
add(209, 1, "d", "Zul'Farrak",                       "Zul'Farrak")
add(349, 1, "d", "Maraudon",                         "Maraudon")
add(109, 1, "d", "Templo de Atal'Hakkar",            "Sunken Temple")
add(230, 1, "d", "Profundidades de Roca Negra",      "Blackrock Depths")
add(229, 1, "d", "Cumbre de Roca Negra",             "Blackrock Spire")
add(429, 1, "d", "La Masacre",                       "Dire Maul")
add(289, 1, "d", "Scholomance",                      "Scholomance")
add(329, 1, "d", "Stratholme",                       "Stratholme")
-- VANILLA - Bandas
add(409, 1, "r", "Núcleo de Magma",                  "Molten Core")
add(469, 1, "r", "Guarida Alanegra",                 "Blackwing Lair")
add(309, 1, "r", "Zul'Gurub",                        "Zul'Gurub")
add(509, 1, "r", "Ruinas de Ahn'Qiraj",              "Ruins of Ahn'Qiraj")
add(531, 1, "r", "Templo de Ahn'Qiraj",              "Temple of Ahn'Qiraj")

-- TBC - Mazmorras
add(543, 2, "d", "Murallas del Fuego Infernal",      "Hellfire Ramparts")
add(542, 2, "d", "El Horno de Sangre",               "The Blood Furnace")
add(547, 2, "d", "Recintos de los Esclavos",         "The Slave Pens")
add(546, 2, "d", "La Sotiénaga",                     "The Underbog")
add(557, 2, "d", "Tumbas de Maná",                   "Mana-Tombs")
add(558, 2, "d", "Criptas Auchenai",                 "Auchenai Crypts")
add(560, 2, "d", "Antiguas Laderas de Trabalomas",   "Old Hillsbrad Foothills")
add(556, 2, "d", "Salas Sethekk",                    "Sethekk Halls")
add(555, 2, "d", "Laberinto de las Sombras",         "Shadow Labyrinth")
add(545, 2, "d", "La Cámara de Vapor",               "The Steamvault")
add(540, 2, "d", "Las Salas Arrasadas",              "The Shattered Halls")
add(554, 2, "d", "El Mechanar",                      "The Mechanar")
add(553, 2, "d", "El Invernadero",                   "The Botanica")
add(552, 2, "d", "El Arcatraz",                      "The Arcatraz")
add(269, 2, "d", "La Ciénaga Negra",                 "The Black Morass")
add(585, 2, "d", "Bancal del Magister",              "Magisters' Terrace")
-- TBC - Bandas
add(532, 2, "r", "Karazhan",                         "Karazhan")
add(565, 2, "r", "Guarida de Gruul",                 "Gruul's Lair")
add(544, 2, "r", "Guarida de Magtheridon",           "Magtheridon's Lair")
add(548, 2, "r", "Caverna Santuario Serpiente",      "Serpentshrine Cavern")
add(550, 2, "r", "El Ojo (Tempest Keep)",            "Tempest Keep")
add(534, 2, "r", "Cumbre Hyjal",                     "Hyjal Summit")
add(564, 2, "r", "Templo Oscuro",                    "Black Temple")
add(580, 2, "r", "Meseta de la Fuente del Sol",      "Sunwell Plateau")

-- WotLK - Mazmorras
add(574, 3, "d", "Fortaleza de Utgarde",             "Utgarde Keep")
add(576, 3, "d", "El Nexo",                          "The Nexus")
add(601, 3, "d", "Azjol-Nerub",                      "Azjol-Nerub")
add(619, 3, "d", "Ahn'kahet: El Antiguo Reino",      "Ahn'kahet")
add(600, 3, "d", "Fortaleza de Drak'Tharon",         "Drak'Tharon Keep")
add(608, 3, "d", "Fuerte Violeta",                   "The Violet Hold")
add(604, 3, "d", "Gundrak",                          "Gundrak")
add(599, 3, "d", "Cámaras de Piedra",                "Halls of Stone")
add(602, 3, "d", "Cámaras de Relámpagos",            "Halls of Lightning")
add(578, 3, "d", "El Oculus",                        "The Oculus")
add(575, 3, "d", "Pináculo de Utgarde",              "Utgarde Pinnacle")
add(595, 3, "d", "Ajusticiamiento de Stratholme",    "Culling of Stratholme")
add(650, 3, "d", "Prueba del Campeón",               "Trial of the Champion")
add(632, 3, "d", "Forja de Almas",                   "The Forge of Souls")
add(658, 3, "d", "Foso de Saron",                    "Pit of Saron")
add(668, 3, "d", "Cámaras de Reflexión",             "Halls of Reflection")
-- WotLK - Bandas
add(533, 3, "r", "Naxxramas",                        "Naxxramas")
add(615, 3, "r", "Sagrario Obsidiana",               "Obsidian Sanctum")
add(616, 3, "r", "El Ojo de la Eternidad",           "Eye of Eternity")
add(603, 3, "r", "Ulduar",                           "Ulduar")
add(649, 3, "r", "Prueba del Cruzado",               "Trial of the Crusader")
add(249, 3, "r", "Guarida de Onyxia",                "Onyxia's Lair")
add(631, 3, "r", "Ciudadela de la Corona de Hielo",  "Icecrown Citadel")
add(724, 3, "r", "Sagrario Rubí",                    "Ruby Sanctum")

local INST_BY_MAP = {}
for _, i in ipairs(INST) do INST_BY_MAP[i.map] = i end

-- Jefe objetivo de cada instancia (nombres tal como aparecen en la base de datos, en ingles)
local BOSS_INFO = {
    [389] = "Bazzalan",
    [43]  = "Mutanus the Devourer",
    [36]  = "Edwin VanCleef",
    [33]  = "Archmage Arugal",
    [48]  = "Aku'mai",
    [34]  = "Bazil Thredd",
    [90]  = "Mekgineer Thermaplugg",
    [47]  = "Charlga Razorflank",
    [189] = "High Inquisitor Whitemane",
    [129] = "Amnennar the Coldbringer",
    [70]  = "Archaedas",
    [209] = "Chief Ukorz Sandscalp",
    [349] = "Princess Theradras",
    [109] = "Shade of Eranikus",
    [230] = "Emperor Dagran Thaurissan",
    [229] = "General Drakkisath",
    [429] = "King Gordok / Prince Tortheldrin / Immol'thar",
    [289] = "Darkmaster Gandling",
    [329] = "Baron Rivendare",
    [409] = "Ragnaros",
    [469] = "Nefarian",
    [309] = "Hakkar",
    [509] = "Ossirian the Unscarred",
    [531] = "C'Thun",
    [543] = "Nazan",
    [542] = "Keli'dan the Breaker",
    [547] = "Quagmirran",
    [546] = "The Black Stalker",
    [557] = "Nexus-Prince Shaffar",
    [558] = "Exarch Maladaar",
    [560] = "Epoch Hunter",
    [556] = "Talon King Ikiss",
    [555] = "Murmur",
    [545] = "Warlord Kalithresh",
    [540] = "Warchief Kargath Bladefist",
    [554] = "Pathaleon the Calculator",
    [553] = "Warp Splinter",
    [552] = "Harbinger Skyriss",
    [269] = "Aeonus",
    [585] = "Kael'thas Sunstrider",
    [532] = "Prince Malchezaar",
    [565] = "Gruul the Dragonkiller",
    [544] = "Magtheridon",
    [548] = "Lady Vashj",
    [550] = "Kael'thas Sunstrider",
    [534] = "Archimonde",
    [564] = "Illidan Stormrage",
    [580] = "Kil'jaeden",
    [574] = "Ingvar the Plunderer",
    [576] = "Keristrasza",
    [601] = "Anub'arak",
    [619] = "Herald Volazj",
    [600] = "The Prophet Tharon'ja",
    [608] = "Cyanigosa",
    [604] = "Gal'darah",
    [599] = "Sjonnir The Ironshaper",
    [602] = "Loken",
    [578] = "Ley-Guardian Eregos",
    [575] = "King Ymiron",
    [595] = "Mal'Ganis",
    [650] = "The Black Knight",
    [632] = "Devourer of Souls",
    [658] = "Scourgelord Tyrannus",
    [668] = "Falric / Marwyn / The Lich King",
    [533] = "Kel'Thuzad",
    [615] = "Sartharion",
    [616] = "Malygos",
    [603] = "Yogg-Saron",
    [649] = "Anub'arak",
    [249] = "Onyxia",
    [631] = "The Lich King",
    [724] = "Halion",
}

local BOSS_NOTE = {
    [189] = { es = "(Catedral Escarlata)", en = "(Scarlet Cathedral)" },
    [668] = { es = "(se registra al conseguir el logro)", en = "(tracked via the achievement)" },
}
local ANY_BOSS = { [429] = true }  -- basta con matar a uno de la lista

-- Fases (identicas al servidor)
local function PHASE(exp, kind, diff, nes, nen, ses, sen, needes, needen, ones, oneen)
    return { exp = exp, kind = kind, diff = diff,
             name_es = nes, name_en = nen, section_es = ses, section_en = sen,
             need_es = needes, need_en = needen, one_es = ones, one_en = oneen }
end
local PHASES = {
    PHASE(1, "d", 0, "Vanilla - Mazmorras", "Vanilla - Dungeons", "Mazmorras", "Dungeons",
          "mazmorras de Vanilla", "Vanilla dungeons", "mazmorra de Vanilla", "Vanilla dungeon"),
    PHASE(1, "r", nil, "Vanilla - Bandas", "Vanilla - Raids", "Bandas", "Raids",
          "bandas de Vanilla", "Vanilla raids", "banda de Vanilla", "Vanilla raid"),
    PHASE(2, "d", 0, "TBC - Mazmorras Normal", "TBC - Normal Dungeons", "Mazmorras (Normal)", "Dungeons (Normal)",
          "mazmorras de TBC en Normal", "normal TBC dungeons", "mazmorra de TBC en Normal", "normal TBC dungeon"),
    PHASE(2, "d", 1, "TBC - Mazmorras Heroico", "TBC - Heroic Dungeons", "Mazmorras (Heroico)", "Dungeons (Heroic)",
          "mazmorras de TBC en Heroico", "heroic TBC dungeons", "mazmorra de TBC en Heroico", "heroic TBC dungeon"),
    PHASE(2, "r", nil, "TBC - Bandas", "TBC - Raids", "Bandas", "Raids",
          "bandas de TBC", "TBC raids", "banda de TBC", "TBC raid"),
    PHASE(3, "d", 0, "WotLK - Mazmorras Normal", "WotLK - Normal Dungeons", "Mazmorras (Normal)", "Dungeons (Normal)",
          "mazmorras de WotLK en Normal", "normal WotLK dungeons", "mazmorra de WotLK en Normal", "normal WotLK dungeon"),
    PHASE(3, "d", 1, "WotLK - Mazmorras Heroico", "WotLK - Heroic Dungeons", "Mazmorras (Heroico)", "Dungeons (Heroic)",
          "mazmorras de WotLK en Heroico", "heroic WotLK dungeons", "mazmorra de WotLK en Heroico", "heroic WotLK dungeon"),
    PHASE(3, "r", nil, "WotLK - Bandas", "WotLK - Raids", "Bandas", "Raids",
          "bandas de WotLK", "WotLK raids", "banda de WotLK", "WotLK raid"),
}

local PHASE_LIST = {}
for p, ph in ipairs(PHASES) do
    PHASE_LIST[p] = {}
    for _, i in ipairs(INST) do
        if i.exp == ph.exp and i.kind == ph.kind then
            tinsert(PHASE_LIST[p], i)
        end
    end
end

local EXPS = {
    { name = "Vanilla",                 phases = { 1, 2 } },
    { name = "The Burning Crusade",     phases = { 3, 4, 5 } },
    { name = "Wrath of the Lich King",  phases = { 6, 7, 8 } },
}

local RAID_DIFF = { [0] = "10N", [1] = "25N", [2] = "10H", [3] = "25H" }

------------------------------------------------------------------------
-- IDIOMAS
------------------------------------------------------------------------
local STR = {
    es = {
        title        = "Mod Progresión",
        phase        = "Fase actual: |cffffd100%d/%d - %s|r",
        phase_done   = "Fase actual: |cff00ff00¡Progresión completada!|r",
        all_done     = "Has completado todo el contenido de progresión.",
        unlock_1     = "Falta |cffff4040%d %s|r para desbloquear: |cffffd100%s|r",
        unlock_n     = "Faltan |cffff4040%d %s|r para desbloquear: |cffffd100%s|r",
        final_1      = "Falta |cffff4040%d %s|r para completar toda la progresión.",
        final_n      = "Faltan |cffff4040%d %s|r para completar toda la progresión.",
        locked       = "  - bloqueado",
        target       = "Objetivo:",
        anyof        = "Uno de: ",
        refresh      = "Actualizar",
        unsynced     = "Sin sincronizar",
        synced       = "Sincronizado: %s",
        updated      = "Actualizado: %s",
        done_msg     = "Instancia completada: %s",
        toast_done   = "¡Instancia completada!",
        toast_phase  = "¡Fase desbloqueada!",
        toast_all    = "¡Progresión completa!",
        toast_test   = "Mazmorra de prueba",
        tab_settings = "Ajustes",
        set_lang     = "Idioma",
        set_toast    = "Aviso de logro",
        set_hint     = "Es la ventana que aparece al completar una instancia. Puedes colocarla donde quieras en la pantalla.",
        set_test     = "Probar",
        set_move     = "Mover",
        set_lock     = "Fijar posición",
        set_reset    = "Restablecer posición",
        toast_move_h = "Arrastra esta ventana",
        toast_move_t = "Pulsa Fijar posición al acabar",
        unlocked_msg = "¡Nueva fase desbloqueada: %s!",
        all_msg      = "¡Has completado TODA la progresión!",
        tip_done     = "Progresión completada",
        tip_phase    = "Fase %d: %s",
        tip_left     = "Clic izquierdo: abrir/cerrar",
        tip_right    = "Clic derecho: sincronizar",
        offline_title = "|cffff4040Mod no detectado|r",
        offline_msg  = "|cffff4040El servidor no responde: el script Mod_Progresion no está cargado o está desactivado.|r",
        offline_chat = "El servidor no responde. El script Mod_Progresion no está cargado o está desactivado.",
        disabled_msg = "|cffff8000Mod desactivado en este servidor: no hay restricciones de progresión.|r",
        tip_offline  = "Servidor sin respuesta: script no cargado",
        tip_disabled = "Mod desactivado en el servidor",
        choice_title = "Elige tu aventura",
        choice_intro = "Esta decisión define cómo se desbloquean las mazmorras y bandas con este personaje.",
        choice_prog_btn  = "Aventura con progresión",
        choice_prog_desc = "Las mazmorras y bandas se desbloquean por fases: Vanilla, TBC y WotLK. Debes completar cada fase para acceder a la siguiente.",
        choice_free_btn  = "Aventura libre (sin progresión)",
        choice_free_desc = "Acceso libre a todas las mazmorras y bandas. No se aplica ninguna restricción.",
        choice_note  = "La elección es definitiva (solo un GM puede cambiarla). Si subes de nivel sin elegir, se asignará Aventura libre.",
        help_title   = "Bienvenido a Mod Progresión",
        help_text    = "Este servidor reparte las |cff7a1a0amazmorras y bandas|r en |cff7a1a0a8 fases|r, de Vanilla a Wrath:\n\n" ..
                       "  |cff1f5c1a1.|r Vanilla: mazmorras, después bandas\n" ..
                       "  |cff1f5c1a2.|r The Burning Crusade: mazmorras Normal, Heroico y bandas\n" ..
                       "  |cff1f5c1a3.|r Wrath of the Lich King: mazmorras Normal, Heroico y bandas\n\n" ..
                       "Para pasar a la siguiente fase debes completar |cff7a1a0atodo|r el contenido de la actual matando a su jefe final. " ..
                       "Si intentas entrar en una instancia que aún no tienes desbloqueada, volverás a tu punto de hogar.\n\n" ..
                       "|cff9a1020Caballeros de la Muerte|r: si eliges progresión, todo Vanilla se marca como completado y empiezas directamente en TBC.\n\n" ..
                       "Consulta tu avance y el jefe que debes matar con |cff7a1a0a/progreso|r o con el botón de la calavera del minimapa.\n\n" ..
                       "A continuación elegirás cómo quieres jugar: con progresión o libre.",
        next_btn     = "Siguiente",
        back_btn     = "Atrás",
        page_fmt     = "%d / 2",
        m_dk_head       = "Como Caballero de la Muerte, todo el contenido de Vanilla se ha marcado como completado.",
        m_blocked       = "No puedes entrar a %s. Requiere la Fase %d (%s). Tu fase actual es la %d (%s): te faltan %d por completar.",
        m_blocked_area  = "Instancia bloqueada: completa la Fase %d primero.",
        m_sys_on        = "El sistema de progresión ha sido ACTIVADO.",
        m_sys_off       = "El sistema de progresión ha sido DESACTIVADO: ya no hay restricciones de entrada.",
        m_status_on     = "Estado del sistema: ACTIVADO",
        m_status_off    = "Estado del sistema: DESACTIVADO",
        m_choose_disabled = "El sistema está desactivado: no hace falta elegir aventura.",
        m_choose_locked = "Tu aventura ya está elegida y no se puede cambiar. Contacta con un GM.",
        m_gm_only       = "Solo para GM.",
        m_mode_reset    = "Elección de aventura reiniciada.",
        m_mode_info     = "Tipo de aventura: %s (uso: .progreso aventura progresion o libre)",
        m_add_usage     = "Uso: .progreso add <mapId> [dificultad]",
        m_reset_done    = "Progreso reiniciado.",
        m_usage         = "Uso: .progreso [sync / status / aventura progresion o libre / on / off / add <mapId> [dif] / reset]",
        m_sum_disabled  = "El mod está DESACTIVADO: no hay restricciones de entrada.",
        m_sum_mode      = "Tipo de aventura: %s",
        m_sum_phase     = "Fase actual: %d - %s",
        m_sum_all       = "Has completado TODAS las fases.",
        m_sum_line      = "  Fase %d - %s: %d/%d",
        lbl_prog        = "CON progresión",
        lbl_free        = "LIBRE (sin progresión)",
        lbl_none        = "sin elegir",
        diff_normal     = "Normal",
        diff_heroic     = "Heroico",
        confirm_prog = "¿Elegir |cffffd100Aventura con progresión|r?\n\nEsta elección es definitiva.",
        confirm_free = "¿Elegir |cffffd100Aventura libre (sin progresión)|r?\n\nEsta elección es definitiva.",
        ask_msg      = "Elige tu tipo de aventura (con o sin progresión): escribe /progreso.",
        chosen_prog  = "Aventura elegida: con progresión.",
        chosen_free  = "Aventura elegida: libre (sin progresión).",
        auto_free    = "Has subido de nivel sin elegir: se te ha asignado Aventura libre (sin progresión).",
        auto_prog    = "Has subido de nivel sin elegir: se te ha asignado Aventura con progresión.",
        mode_prog_label = "Aventura con progresión",
        mode_free_label = "Aventura libre",
        mode_ask_label  = "Elige tu aventura",
        free_msg     = "|cff66ccffAventura libre: este personaje no tiene restricciones de progresión.|r",
        tip_free     = "Aventura libre (sin progresión)",
        tip_prog     = "Aventura con progresión",
        tip_ask      = "Pendiente: elige tu aventura",
    },
    en = {
        title        = "Mod Progression",
        phase        = "Current phase: |cffffd100%d/%d - %s|r",
        phase_done   = "Current phase: |cff00ff00Progression complete!|r",
        all_done     = "You have completed all progression content.",
        unlock_1     = "|cffff4040%d %s|r left to unlock: |cffffd100%s|r",
        unlock_n     = "|cffff4040%d %s|r left to unlock: |cffffd100%s|r",
        final_1      = "|cffff4040%d %s|r left to complete all progression.",
        final_n      = "|cffff4040%d %s|r left to complete all progression.",
        locked       = "  - locked",
        target       = "Target:",
        anyof        = "Any of: ",
        refresh      = "Refresh",
        unsynced     = "Not synced",
        synced       = "Synced: %s",
        updated      = "Updated: %s",
        done_msg     = "Instance completed: %s",
        toast_done   = "Instance completed!",
        toast_phase  = "Phase unlocked!",
        toast_all    = "Progression complete!",
        toast_test   = "Test dungeon",
        tab_settings = "Settings",
        set_lang     = "Language",
        set_toast    = "Achievement popup",
        set_hint     = "This is the window shown when you complete an instance. You can place it anywhere on the screen.",
        set_test     = "Test",
        set_move     = "Move",
        set_lock     = "Lock position",
        set_reset    = "Reset position",
        toast_move_h = "Drag this window",
        toast_move_t = "Click Lock position when done",
        unlocked_msg = "New phase unlocked: %s!",
        all_msg      = "You have completed ALL progression!",
        tip_done     = "Progression complete",
        tip_phase    = "Phase %d: %s",
        tip_left     = "Left-click: open/close",
        tip_right    = "Right-click: sync",
        offline_title = "|cffff4040Mod not detected|r",
        offline_msg  = "|cffff4040No reply from the server: the Mod_Progresion script is not loaded or is disabled.|r",
        offline_chat = "No reply from the server. The Mod_Progresion script is not loaded or is disabled.",
        disabled_msg = "|cffff8000Mod disabled on this server: there are no progression restrictions.|r",
        tip_offline  = "No server reply: script not loaded",
        tip_disabled = "Mod disabled on the server",
        choice_title = "Choose your adventure",
        choice_intro = "This decision defines how dungeons and raids unlock for this character.",
        choice_prog_btn  = "Progression adventure",
        choice_prog_desc = "Dungeons and raids unlock in phases: Vanilla, TBC and WotLK. You must complete each phase to reach the next one.",
        choice_free_btn  = "Free adventure (no progression)",
        choice_free_desc = "Free access to all dungeons and raids. No restrictions apply.",
        choice_note  = "The choice is permanent (only a GM can change it). If you level up without choosing, Free adventure is assigned.",
        help_title   = "Welcome to Mod Progression",
        help_text    = "This server splits |cff7a1a0adungeons and raids|r into |cff7a1a0a8 phases|r, from Vanilla to Wrath:\n\n" ..
                       "  |cff1f5c1a1.|r Vanilla: dungeons, then raids\n" ..
                       "  |cff1f5c1a2.|r The Burning Crusade: Normal dungeons, Heroic dungeons and raids\n" ..
                       "  |cff1f5c1a3.|r Wrath of the Lich King: Normal dungeons, Heroic dungeons and raids\n\n" ..
                       "To move on to the next phase you must complete |cff7a1a0aall|r the content of the current one by killing its final boss. " ..
                       "If you try to enter an instance you have not unlocked yet, you will be sent back to your hearthstone location.\n\n" ..
                       "|cff9a1020Death Knights|r: if you choose progression, all of Vanilla is marked as completed and you start directly in TBC.\n\n" ..
                       "Check your progress and the boss you need to kill with |cff7a1a0a/progreso|r or the skull button on the minimap.\n\n" ..
                       "Next you will choose how to play: with progression or free.",
        next_btn     = "Next",
        back_btn     = "Back",
        page_fmt     = "%d / 2",
        m_dk_head       = "As a Death Knight, all Vanilla content has been marked as completed.",
        m_blocked       = "You cannot enter %s. It requires Phase %d (%s). Your current phase is %d (%s): %d left to complete.",
        m_blocked_area  = "Instance locked: complete Phase %d first.",
        m_sys_on        = "The progression system has been ENABLED.",
        m_sys_off       = "The progression system has been DISABLED: there are no entry restrictions now.",
        m_status_on     = "System status: ENABLED",
        m_status_off    = "System status: DISABLED",
        m_choose_disabled = "The system is disabled: there is no need to choose an adventure.",
        m_choose_locked = "Your adventure is already chosen and cannot be changed. Contact a GM.",
        m_gm_only       = "GM only.",
        m_mode_reset    = "Adventure choice has been reset.",
        m_mode_info     = "Adventure type: %s (usage: .progreso aventura progresion or libre)",
        m_add_usage     = "Usage: .progreso add <mapId> [difficulty]",
        m_reset_done    = "Progress has been reset.",
        m_usage         = "Usage: .progreso [sync / status / aventura progresion or libre / on / off / add <mapId> [diff] / reset]",
        m_sum_disabled  = "The mod is DISABLED: there are no entry restrictions.",
        m_sum_mode      = "Adventure type: %s",
        m_sum_phase     = "Current phase: %d - %s",
        m_sum_all       = "You have completed ALL phases.",
        m_sum_line      = "  Phase %d - %s: %d/%d",
        lbl_prog        = "WITH progression",
        lbl_free        = "FREE (no progression)",
        lbl_none        = "not chosen",
        diff_normal     = "Normal",
        diff_heroic     = "Heroic",
        confirm_prog = "Choose |cffffd100Progression adventure|r?\n\nThis choice is permanent.",
        confirm_free = "Choose |cffffd100Free adventure (no progression)|r?\n\nThis choice is permanent.",
        ask_msg      = "Choose your adventure type (with or without progression): type /progreso.",
        chosen_prog  = "Adventure chosen: progression.",
        chosen_free  = "Adventure chosen: free (no progression).",
        auto_free    = "You leveled up without choosing: Free adventure (no progression) was assigned.",
        auto_prog    = "You leveled up without choosing: Progression adventure was assigned.",
        mode_prog_label = "Progression adventure",
        mode_free_label = "Free adventure",
        mode_ask_label  = "Choose your adventure",
        free_msg     = "|cff66ccffFree adventure: this character has no progression restrictions.|r",
        tip_free     = "Free adventure (no progression)",
        tip_prog     = "Progression adventure",
        tip_ask      = "Pending: choose your adventure",
    },
}

local function lang() return (db and db.lang) or "es" end

local function T(key, ...)
    local s = STR[lang()][key] or STR.es[key] or key
    if select("#", ...) > 0 then return string.format(s, ...) end
    return s
end

local function PH(p, field) return PHASES[p][field .. "_" .. lang()] end

------------------------------------------------------------------------
-- LOGICA
------------------------------------------------------------------------
local function isDone(set, i, diff)
    if i.kind == "r" then
        for d = 0, 3 do
            if set[i.map .. ":" .. d] then return true end
        end
        return false
    end
    return set[i.map .. ":" .. diff] and true or false
end

local function phaseCounts(set, p)
    local done = 0
    for _, i in ipairs(PHASE_LIST[p]) do
        if isDone(set, i, PHASES[p].diff or 0) then done = done + 1 end
    end
    return done, #PHASE_LIST[p]
end

local function computePhase(set)
    local p = 1
    while p <= #PHASES do
        local d, t = phaseCounts(set, p)
        if d < t then break end
        p = p + 1
    end
    return p
end

local function currentPhase()
    return db.phase or computePhase(db.done)
end

local waitLeft            -- segundos restantes esperando respuesta del servidor (nil = no se espera)
local waitFrame = CreateFrame("Frame")
waitFrame:SetScript("OnUpdate", function(self, elapsed)
    if not waitLeft then return end
    waitLeft = waitLeft - elapsed
    if waitLeft <= 0 then
        waitLeft = nil
        if MP.state ~= "offline" then
            MP.state = "offline"
            DEFAULT_CHAT_FRAME:AddMessage("|cffff4040[" .. T("title") .. "]|r " .. T("offline_chat"))
        end
        MP.Refresh()
    end
end)

local function requestSync()
    waitLeft = 5
    SendChatMessage(".progreso sync", "SAY")
end

------------------------------------------------------------------------
-- INTERFAZ
------------------------------------------------------------------------
local ICON_OK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local ICON_NO = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"

local frame, titleText, modeText, phaseText, bar, barText, missingText, content, syncText, refreshBtn
local tabButtons, langButtons = {}, {}
local listBG, settingsPanel
local sw = {}   -- widgets de la pestana de ajustes
local SETTINGS_TAB = 4
local rows = {}
local nrows = 0
MP.tab = 1
MP.syncKind, MP.syncTime = nil, nil
MP.state = "unknown"   -- unknown | ok | disabled | offline
MP.mode  = nil         -- nil | "ask" | 0 (libre) | 1 (con progresion)

local function nextRow(fontObject)
    nrows = nrows + 1
    local r = rows[nrows]
    if not r then
        r = content:CreateFontString(nil, "OVERLAY", fontObject)
        r:SetJustifyH("LEFT")
        rows[nrows] = r
    end
    r:SetFontObject(fontObject)
    r:Show()
    return r
end

local function updateSyncText()
    if not syncText then return end
    if MP.syncKind then
        syncText:SetText(T(MP.syncKind, MP.syncTime))
    else
        syncText:SetText(T("unsynced"))
    end
end

local function updateHeaderCore()
    local set = db.done
    local p = currentPhase()

    if p > #PHASES then
        phaseText:SetText(T("phase_done"))
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        bar:SetStatusBarColor(0, 0.8, 0)
        barText:SetText("100%")
        missingText:SetText(T("all_done"))
        return
    end

    local d, t = phaseCounts(set, p)
    phaseText:SetText(T("phase", p, #PHASES, PH(p, "name")))
    bar:SetMinMaxValues(0, t)
    bar:SetValue(d)
    bar:SetStatusBarColor(0.1, 0.6, 1)
    barText:SetText(string.format("%d / %d", d, t))

    local missing = t - d
    local one = (missing == 1)
    local noun = one and PH(p, "one") or PH(p, "need")
    if p < #PHASES then
        missingText:SetText(T(one and "unlock_1" or "unlock_n", missing, noun, PH(p + 1, "name")))
    else
        missingText:SetText(T(one and "final_1" or "final_n", missing, noun))
    end
end

function MP.UpdateHeader()
    bar:Show()
    updateHeaderCore()
    if MP.state == "offline" then
        phaseText:SetText(T("offline_title"))
        bar:Hide()
        missingText:SetText(T("offline_msg"))
    elseif MP.state == "disabled" then
        missingText:SetText(T("disabled_msg"))
    elseif MP.mode == 0 then
        missingText:SetText(T("free_msg"))
    end
    if modeText then
        if MP.mode == 1 then
            modeText:SetText("|cff80ff80" .. T("mode_prog_label") .. "|r")
        elseif MP.mode == 0 then
            modeText:SetText("|cff66ccff" .. T("mode_free_label") .. "|r")
        elseif MP.mode == "ask" then
            modeText:SetText("|cffffd100" .. T("mode_ask_label") .. "|r")
        else
            modeText:SetText("")
        end
    end
    if MP.icon then
        MP.icon:SetDesaturated(MP.state == "offline" or MP.state == "disabled")
    end
end

function MP.ApplyLang()
    if not frame then return end
    titleText:SetText(T("title"))
    refreshBtn:SetText(T("refresh"))
    for code, b in pairs(langButtons) do
        if code == lang() then b:Disable() else b:Enable() end
    end
    updateSyncText()
    if tabButtons[SETTINGS_TAB] then tabButtons[SETTINGS_TAB]:SetText(T("tab_settings")) end
    if sw.langLabel then
        sw.langLabel:SetText(T("set_lang"))
        sw.toastLabel:SetText(T("set_toast"))
        sw.hint:SetText(T("set_hint"))
        sw.test:SetText(T("set_test"))
        sw.reset:SetText(T("set_reset"))
        local moving = MP.ToastIsMoving and MP.ToastIsMoving()
        sw.move:SetText(moving and T("set_lock") or T("set_move"))
    end
    if MP.ToastRetext then MP.ToastRetext() end
    if MP.ApplyChoiceLang then MP.ApplyChoiceLang() end
end

function MP.Refresh()
    if not frame then return end
    MP.UpdateHeader()

    for idx, b in ipairs(tabButtons) do
        if idx == MP.tab then b:Disable() else b:Enable() end
    end

    if MP.tab == SETTINGS_TAB then
        listBG:Hide()
        settingsPanel:Show()
        return
    end
    settingsPanel:Hide()
    listBG:Show()
    if MP.ToastMoveEnd then MP.ToastMoveEnd() end

    nrows = 0
    local y = 4
    local set = db.done
    local cur = currentPhase()

    for _, p in ipairs(EXPS[MP.tab].phases) do
        local ph = PHASES[p]
        local d, t = phaseCounts(set, p)
        local locked   = (p > cur) and MP.state ~= "disabled" and MP.mode ~= 0
        local complete = (d == t)

        local h = nextRow("GameFontNormal")
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", content, "TOPLEFT", 6, -y)
        local col = complete and "|cff00ff00" or (locked and "|cff808080" or "|cffffd100")
        h:SetText(string.format("%s%s  (%d/%d)%s|r", col, PH(p, "section"), d, t, locked and T("locked") or ""))
        y = y + 22

        for _, i in ipairs(PHASE_LIST[p]) do
            local done = isDone(set, i, ph.diff or 0)
            local r = nextRow("GameFontHighlight")
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 18, -y)

            local name = i[lang()]
            local txt
            local step = 16
            if done then
                txt = ICON_OK .. " |cff00ff00" .. name .. "|r"
                if i.kind == "r" and i.exp == 3 then
                    local tags = {}
                    for dd = 0, 3 do
                        if set[i.map .. ":" .. dd] then tags[#tags + 1] = RAID_DIFF[dd] end
                    end
                    if #tags > 0 then txt = txt .. "  |cff00ff00[" .. table.concat(tags, " ") .. "]|r" end
                end
            else
                local c = locked and "|cff808080" or "|cffff4040"
                txt = ICON_NO .. " " .. c .. name .. "|r"
                local boss = BOSS_INFO[i.map]
                if boss then
                    local info = (ANY_BOSS[i.map] and T("anyof") or "") .. boss
                    if BOSS_NOTE[i.map] then info = info .. " " .. BOSS_NOTE[i.map][lang()] end
                    if locked then
                        txt = txt .. "\n      |cff666666" .. T("target") .. " " .. info .. "|r"
                    else
                        txt = txt .. "\n      |cffffd100" .. T("target") .. "|r |cffffffff" .. info .. "|r"
                    end
                    step = 30
                end
            end
            r:SetText(txt)
            y = y + step
        end
        y = y + 10
    end

    for k = nrows + 1, #rows do rows[k]:Hide() end
    content:SetHeight(y + 4)
end

function MP.SetLang(code)
    if code ~= "es" and code ~= "en" then return end
    db.lang = code
    MP.ApplyLang()
    MP.Refresh()
end

local function selectTab(idx)
    MP.tab = idx
    MP.Refresh()
end

local function createUI()
    local ok, f = pcall(CreateFrame, "Frame", "ModProgFrame", UIParent, "UIPanelDialogTemplate")
    if not ok or not f then
        -- Alternativa por si la plantilla no existiera
        f = CreateFrame("Frame", "ModProgFrame", UIParent)
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
    end
    frame = f
    f:SetSize(540, 580)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", function() MP.Refresh() end)
    f:Hide()
    tinsert(UISpecialFrames, "ModProgFrame")  -- se cierra con ESC

    titleText = _G["ModProgFrameTitle"]
    if not titleText then
        titleText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleText:SetPoint("TOP", f, "TOP", 0, -10)
    end

    modeText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    modeText:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -13)

    -- Cabecera
    phaseText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    phaseText:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -36)

    bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(500, 18)
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -64)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetTexture(0, 0, 0, 0.5)
    barText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    barText:SetPoint("CENTER", bar, "CENTER")

    missingText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    missingText:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -88)
    missingText:SetWidth(500)
    missingText:SetHeight(28)
    missingText:SetJustifyH("LEFT")
    missingText:SetJustifyV("TOP")

    -- Pestañas
    for idx = 1, SETTINGS_TAB do
        local b = CreateFrame("Button", "ModProgTab" .. idx, f, "UIPanelButtonTemplate")
        b:SetSize(124, 24)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (idx - 1) * 128, -120)
        b:SetText(EXPS[idx] and EXPS[idx].name or "")
        b:SetScript("OnClick", function() selectTab(idx) end)
        tabButtons[idx] = b
    end

    -- Lista con scroll
    listBG = CreateFrame("Frame", nil, f)
    listBG:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -150)
    listBG:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 40)
    listBG:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    listBG:SetBackdropColor(0, 0, 0, 0.6)

    local sf = CreateFrame("ScrollFrame", "ModProgScroll", listBG, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", listBG, "TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", listBG, "BOTTOMRIGHT", -28, 6)
    content = CreateFrame("Frame", nil, sf)
    content:SetSize(460, 10)
    sf:SetScrollChild(content)

    -- Pie: actualizar + selector de idioma + estado de sincronizacion
    refreshBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refreshBtn:SetSize(100, 22)
    refreshBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 12)
    refreshBtn:SetScript("OnClick", requestSync)

    -- Panel de ajustes (cuarta pestana)
    settingsPanel = CreateFrame("Frame", nil, f)
    settingsPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -150)
    settingsPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 40)
    settingsPanel:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    settingsPanel:SetBackdropColor(0, 0, 0, 0.6)
    settingsPanel:Hide()

    sw.langLabel = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    sw.langLabel:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 16, -16)

    local langs = { { "es", "Español" }, { "en", "English" } }
    for idx, l in ipairs(langs) do
        local b = CreateFrame("Button", "ModProgLang" .. l[1], settingsPanel, "UIPanelButtonTemplate")
        b:SetSize(100, 24)
        b:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 16 + (idx - 1) * 106, -44)
        b:SetText(l[2])
        b:SetScript("OnClick", function() MP.SetLang(l[1]) end)
        langButtons[l[1]] = b
    end

    sw.toastLabel = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    sw.toastLabel:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 16, -92)

    sw.hint = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sw.hint:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 16, -118)
    sw.hint:SetWidth(440)
    sw.hint:SetJustifyH("LEFT")

    sw.test = CreateFrame("Button", nil, settingsPanel, "UIPanelButtonTemplate")
    sw.test:SetSize(110, 24)
    sw.test:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 16, -160)
    sw.test:SetScript("OnClick", function() MP.ToastTest() end)

    sw.move = CreateFrame("Button", nil, settingsPanel, "UIPanelButtonTemplate")
    sw.move:SetSize(130, 24)
    sw.move:SetPoint("LEFT", sw.test, "RIGHT", 6, 0)
    sw.move:SetScript("OnClick", function() MP.ToastMoveToggle() end)

    sw.reset = CreateFrame("Button", nil, settingsPanel, "UIPanelButtonTemplate")
    sw.reset:SetSize(170, 24)
    sw.reset:SetPoint("LEFT", sw.move, "RIGHT", 6, 0)
    sw.reset:SetScript("OnClick", function() MP.ToastResetPos() end)

    f:SetScript("OnHide", function() if MP.ToastMoveEnd then MP.ToastMoveEnd() end end)

    syncText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    syncText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)

    MP.ApplyLang()
end

------------------------------------------------------------------------
-- VENTANA DE ELECCION DE AVENTURA
------------------------------------------------------------------------
local choiceFrame
local ch = {}   -- fontstrings y botones de la ventana

StaticPopupDialogs["MODPROG_CONFIRM"] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    OnAccept = function() MP.SendChoice(MP.pendingChoice) end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

function MP.SendChoice(kind)
    waitLeft = 5
    SendChatMessage(".progreso aventura " .. kind, "SAY")
end

local function askConfirm(kind)
    MP.pendingChoice = kind
    StaticPopup_Show("MODPROG_CONFIRM", T(kind == "progresion" and "confirm_prog" or "confirm_free"))
end

-- Texturas (carpeta Textures del addon). 512x512 y 256x256: el cliente 3.3.5 exige potencias de 2
local TEX_BG  = "Interface\\AddOns\\Mod_Progresion\\Textures\\ParchmentBG.tga"
local TEX_FIG = "Interface\\AddOns\\Mod_Progresion\\Textures\\DwarfGnome.tga"
local INK     = { 0.20, 0.11, 0.03 }   -- tinta marron oscuro (texto sobre pergamino)
local INK_RED = { 0.45, 0.08, 0.02 }   -- titulos y avisos
local INK_DIM = { 0.35, 0.25, 0.15 }

local function ink(fs, c)
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetShadowOffset(0, 0)          -- sin sombra
    fs:SetShadowColor(0, 0, 0, 0)
end

local function createChoiceUI()
    local f = CreateFrame("Frame", "ModProgChoiceFrame", UIParent)
    choiceFrame = f
    f:SetSize(512, 512)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    -- Fondo de pergamino (ocupa toda la ventana) e imagen decorativa abajo a la derecha
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetTexture(TEX_BG)

    local fig = f:CreateTexture(nil, "ARTWORK")
    fig:SetSize(190, 190)
    fig:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 10)
    fig:SetTexture(TEX_FIG)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)

    ch.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ch.title:SetPoint("TOP", f, "TOP", 0, -18)
    ink(ch.title, INK_RED)

    -- ===== Pagina 1: explicacion =====
    ch.help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ch.help:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -52)
    ch.help:SetWidth(452)
    ch.help:SetJustifyH("LEFT"); ch.help:SetJustifyV("TOP")
    ink(ch.help, INK)

    ch.nextBtn = CreateFrame("Button", "ModProgChoiceNext", f, "UIPanelButtonTemplate")
    ch.nextBtn:SetSize(140, 26)
    ch.nextBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 28, 26)
    ch.nextBtn:SetScript("OnClick", function() MP.SetChoicePage(2) end)

    -- ===== Pagina 2: seleccion =====
    ch.intro = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ch.intro:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -52)
    ch.intro:SetWidth(452)
    ch.intro:SetJustifyH("LEFT"); ch.intro:SetJustifyV("TOP")
    ink(ch.intro, INK)

    ch.progBtn = CreateFrame("Button", "ModProgChoiceProg", f, "UIPanelButtonTemplate")
    ch.progBtn:SetSize(452, 30)
    ch.progBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -92)
    ch.progBtn:SetScript("OnClick", function() askConfirm("progresion") end)

    ch.progDesc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ch.progDesc:SetPoint("TOPLEFT", f, "TOPLEFT", 36, -128)
    ch.progDesc:SetWidth(440)
    ch.progDesc:SetJustifyH("LEFT"); ch.progDesc:SetJustifyV("TOP")
    ink(ch.progDesc, INK)

    ch.freeBtn = CreateFrame("Button", "ModProgChoiceFree", f, "UIPanelButtonTemplate")
    ch.freeBtn:SetSize(452, 30)
    ch.freeBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -180)
    ch.freeBtn:SetScript("OnClick", function() askConfirm("libre") end)

    ch.freeDesc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ch.freeDesc:SetPoint("TOPLEFT", f, "TOPLEFT", 36, -216)
    ch.freeDesc:SetWidth(440)
    ch.freeDesc:SetJustifyH("LEFT"); ch.freeDesc:SetJustifyV("TOP")
    ink(ch.freeDesc, INK)

    ch.note = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ch.note:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -262)
    ch.note:SetWidth(452)
    ch.note:SetJustifyH("LEFT"); ch.note:SetJustifyV("TOP")
    ink(ch.note, INK_RED)

    ch.backBtn = CreateFrame("Button", "ModProgChoiceBack", f, "UIPanelButtonTemplate")
    ch.backBtn:SetSize(140, 26)
    ch.backBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 28, 26)
    ch.backBtn:SetScript("OnClick", function() MP.SetChoicePage(1) end)

    ch.pageText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ch.pageText:SetPoint("LEFT", ch.nextBtn, "RIGHT", 14, 0)
    ink(ch.pageText, INK_DIM)

    MP.choicePage = 1
end

function MP.SetChoicePage(n)
    if not choiceFrame then return end
    MP.choicePage = n
    local first = (n == 1)
    if first then ch.help:Show() else ch.help:Hide() end
    if first then ch.nextBtn:Show() else ch.nextBtn:Hide() end
    for _, w in ipairs({ ch.intro, ch.progBtn, ch.progDesc, ch.freeBtn, ch.freeDesc, ch.note, ch.backBtn }) do
        if first then w:Hide() else w:Show() end
    end
    ch.title:SetText(first and T("help_title") or T("choice_title"))
    ch.pageText:SetText(T("page_fmt", n))
end

function MP.ApplyChoiceLang()
    if not choiceFrame then return end
    ch.help:SetText(T("help_text"))
    ch.nextBtn:SetText(T("next_btn"))
    ch.backBtn:SetText(T("back_btn"))
    ch.intro:SetText(T("choice_intro"))
    ch.progBtn:SetText(T("choice_prog_btn"))
    ch.progDesc:SetText(T("choice_prog_desc"))
    ch.freeBtn:SetText(T("choice_free_btn"))
    ch.freeDesc:SetText(T("choice_free_desc"))
    ch.note:SetText(T("choice_note"))
    MP.SetChoicePage(MP.choicePage or 1)
end

-- Siempre se abre en la pagina 1 (explicacion); si ya estaba abierta se respeta la pagina actual
function MP.ShowChoice()
    if not choiceFrame then createChoiceUI() end
    if not choiceFrame:IsShown() then MP.choicePage = 1 end
    MP.ApplyChoiceLang()
    choiceFrame:Show()
end

function MP.HideChoice()
    if choiceFrame then choiceFrame:Hide() end
end

-- Abre/cierra la ventana principal; si aun no se ha elegido aventura, muestra la eleccion
function MP.Toggle()
    if MP.mode == "ask" and MP.state ~= "disabled" then
        MP.ShowChoice()
        return
    end
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
        requestSync()
    end
end

------------------------------------------------------------------------
-- BOTON DEL MINIMAPA (calavera)
------------------------------------------------------------------------
local mmButton

local function updateMinimapPos()
    local a = math.rad(db.angle or 200)
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
end

local function createMinimapButton()
    local b = CreateFrame("Button", "ModProgMinimapButton", Minimap)
    mmButton = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")

    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    MP.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", b, "TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            requestSync()
        else
            MP.Toggle()
        end
    end)

    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            px, py = px / s, py / s
            db.angle = math.deg(math.atan2(py - my, px - mx))
            updateMinimapPos()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(T("title"))
        local p = currentPhase()
        if p > #PHASES then
            GameTooltip:AddLine(T("tip_done"), 0, 1, 0)
        else
            GameTooltip:AddLine(T("tip_phase", p, PH(p, "name")), 1, 1, 1)
        end
        GameTooltip:AddLine(T("tip_left"), 0.7, 0.7, 0.7)
        GameTooltip:AddLine(T("tip_right"), 0.7, 0.7, 0.7)
        if MP.state == "offline" then
            GameTooltip:AddLine(T("tip_offline"), 1, 0.25, 0.25)
        elseif MP.state == "disabled" then
            GameTooltip:AddLine(T("tip_disabled"), 1, 0.5, 0)
        end
        if MP.mode == 0 then
            GameTooltip:AddLine(T("tip_free"), 0.4, 0.8, 1)
        elseif MP.mode == 1 then
            GameTooltip:AddLine(T("tip_prog"), 0.5, 1, 0.5)
        elseif MP.mode == "ask" then
            GameTooltip:AddLine(T("tip_ask"), 1, 0.82, 0)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    updateMinimapPos()
end

------------------------------------------------------------------------
-- MENSAJES DEL SERVIDOR
------------------------------------------------------------------------
-- Instancia con su dificultad, en el idioma elegido
local function mapLabel(map, diff)
    local i = INST_BY_MAP[map]
    if not i then return tostring(map) end
    local name = i[lang()]
    local lbl = ""
    if i.kind == "r" and i.exp == 3 then
        lbl = RAID_DIFF[diff] or ""
    elseif i.kind == "d" and i.exp > 1 then
        lbl = (diff == 1) and T("diff_heroic") or T("diff_normal")
    end
    if lbl ~= "" then name = name .. " (" .. lbl .. ")" end
    return name
end

local function say(color, text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff" .. color .. "[" .. T("title") .. "] " .. text .. "|r")
end

------------------------------------------------------------------------
-- AVISO ESTILO LOGRO (toast)
-- Ventanita con el aspecto de la alerta de logros de WotLK. Si llegan varios
-- avisos seguidos se encolan y salen uno detras de otro. Click = cerrar.
------------------------------------------------------------------------
local TOAST_FADE_IN, TOAST_HOLD, TOAST_FADE_OUT = 0.35, 5, 1
local toast
local toastQueue = {}

local function toastNext()
    local t = table.remove(toastQueue, 1)
    if not t then
        if toast then toast:Hide() end
        return
    end
    toast.moveMode = false
    toast.header:SetText(t.header)
    toast.name:SetText(t.text)
    toast.icon:SetTexture(t.icon)
    toast.elapsed = 0
    toast:SetAlpha(0)
    toast:Show()
    if t.sound then PlaySound(t.sound) end
end

local function createToast()
    local f = CreateFrame("Frame", "ModProgresionToast", UIParent)
    f:SetWidth(300); f:SetHeight(88)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if self.moveMode then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        if p then db.toastPos = { p, rp or p, x or 0, y or 0 } end
    end)
    f:Hide()

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Alert-Background")
    bg:SetTexCoord(0, 0.605, 0, 0.703)

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetWidth(40); f.icon:SetHeight(40)
    f.icon:SetPoint("LEFT", f, "LEFT", 23, 0)
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local ring = f:CreateTexture(nil, "OVERLAY")
    ring:SetWidth(72); ring:SetHeight(72)
    ring:SetPoint("CENTER", f.icon, "CENTER", 0, 0)
    ring:SetTexture("Interface\\AchievementFrame\\UI-Achievement-IconFrame")
    ring:SetTexCoord(0, 0.5625, 0, 0.5625)

    f.header = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.header:SetPoint("TOP", f, "TOP", 24, -20)
    f.header:SetWidth(200)

    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
    f.name:SetPoint("TOP", f.header, "BOTTOM", 0, -6)
    f.name:SetWidth(200)

    f:SetScript("OnMouseUp", function(self) self.elapsed = TOAST_FADE_IN + TOAST_HOLD end)
    f:SetScript("OnUpdate", function(self, dt)
        if self.moveMode then self:SetAlpha(1) return end
        local e = (self.elapsed or 0) + dt
        self.elapsed = e
        if e < TOAST_FADE_IN then
            self:SetAlpha(e / TOAST_FADE_IN)
        elseif e < TOAST_FADE_IN + TOAST_HOLD then
            self:SetAlpha(1)
        elseif e < TOAST_FADE_IN + TOAST_HOLD + TOAST_FADE_OUT then
            self:SetAlpha(1 - (e - TOAST_FADE_IN - TOAST_HOLD) / TOAST_FADE_OUT)
        else
            self:Hide()
            toastNext()
        end
    end)
    return f
end

local function toastApplyPos()
    toast:ClearAllPoints()
    local p = db.toastPos
    if p and p[1] then
        toast:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    else
        toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200)
    end
end

local function getToast()
    if not toast then
        toast = createToast()
        toastApplyPos()
    end
    return toast
end

function MP.ToastIsMoving() return toast and toast.moveMode and true or false end

function MP.ToastRetext()
    if toast and toast.moveMode then
        toast.header:SetText(T("toast_move_h"))
        toast.name:SetText(T("toast_move_t"))
    end
end

function MP.ToastMoveEnd()
    if not (toast and toast.moveMode) then return end
    toast.moveMode = false
    toast:Hide()
    if sw.move then sw.move:SetText(T("set_move")) end
    toastNext()
end

function MP.ToastMoveToggle()
    getToast()
    if toast.moveMode then
        MP.ToastMoveEnd()
        return
    end
    toast.moveMode = true
    toast.icon:SetTexture("Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
    MP.ToastRetext()
    toast:SetAlpha(1)
    toast:Show()
    sw.move:SetText(T("set_lock"))
end

function MP.ToastResetPos()
    db.toastPos = nil
    getToast()
    toastApplyPos()
end

local lastToastKey, lastToastTime = nil, 0

-- kind: "done" | "phase" | "all"; force = true salta el filtro de duplicados
function MP.Toast(kind, text, force)
    getToast()
    -- el mismo aviso dos veces seguidas en pocos segundos se ignora (evita avisos superpuestos)
    local key = kind .. ":" .. tostring(text)
    local now = GetTime()
    if not force and key == lastToastKey and (now - lastToastTime) < 10 then return end
    lastToastKey, lastToastTime = key, now
    local header = (kind == "phase") and T("toast_phase")
                or (kind == "all") and T("toast_all") or T("toast_done")
    table.insert(toastQueue, {
        header = header,
        text   = text,
        icon   = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
        sound  = (kind == "done") and "QUESTCOMPLETED" or "LevelUp",
    })
    if not toast:IsShown() then toastNext() end
end

function MP.ToastTest()
    MP.Toast("done", T("toast_test"), true)
    MP.Toast("phase", PH(1, "name"), true)
end

-- Avisos del servidor "MSG|codigo|args": el servidor manda el codigo y el texto lo pone el addon
local SRVMSG = {}
SRVMSG.dk_head         = function() say("ffd100", T("m_dk_head")) end
SRVMSG.sys_on          = function() say("00ff00", T("m_sys_on")) end
SRVMSG.sys_off         = function() say("ff8000", T("m_sys_off")) end
SRVMSG.status          = function(on) if on == "1" then say("00ff00", T("m_status_on")) else say("ff8000", T("m_status_off")) end end
SRVMSG.choose_disabled = function() say("ff8000", T("m_choose_disabled")) end
SRVMSG.choose_locked   = function() say("ff0000", T("m_choose_locked")) end
SRVMSG.gm_only         = function() say("ff0000", T("m_gm_only")) end
SRVMSG.mode_reset      = function() say("ffffff", T("m_mode_reset")) end
SRVMSG.add_usage       = function() say("ffffff", T("m_add_usage")) end
SRVMSG.reset_done      = function() say("ffffff", T("m_reset_done")) end
SRVMSG.usage           = function() say("ffffff", T("m_usage")) end
SRVMSG.mode_info       = function(m)
    local label = (m == "1") and T("lbl_prog") or ((m == "0") and T("lbl_free") or T("lbl_none"))
    say("ffffff", T("m_mode_info", label))
end
SRVMSG.blocked = function(map, diff, req, cur, missing)
    map, diff = tonumber(map) or 0, tonumber(diff) or 0
    req, cur, missing = tonumber(req) or 1, tonumber(cur) or 1, tonumber(missing) or 0
    if not PHASES[req] or not PHASES[cur] then return end
    say("ff0000", T("m_blocked", mapLabel(map, diff), req, PH(req, "name"), cur, PH(cur, "name"), missing))
    UIErrorsFrame:AddMessage(T("m_blocked_area", cur), 1, 0.1, 0.1, 1, 3)
end
SRVMSG.summary = function()
    if MP.state == "disabled" then say("ff8000", T("m_sum_disabled")) end
    local label = (MP.mode == 1) and T("lbl_prog") or ((MP.mode == 0) and T("lbl_free") or T("lbl_none"))
    say("ffffff", T("m_sum_mode", label))
    local cur = currentPhase()
    if cur > #PHASES then
        say("ffd100", T("m_sum_all"))
    else
        say("ffd100", T("m_sum_phase", cur, PH(cur, "name")))
    end
    for p = 1, #PHASES do
        local d, t = phaseCounts(db.done, p)
        local color = (d == t) and "00ff00" or ((p <= cur) and "ffffff" or "808080")
        DEFAULT_CHAT_FRAME:AddMessage("|cff" .. color .. T("m_sum_line", p, PH(p, "name"), d, t) .. "|r")
    end
end

local function onServerMessage(msg)
    local cmd, a, b, c, d, e, f = strsplit("|", msg)

    waitLeft = nil  -- el servidor ha respondido
    if cmd == "STATUS" then
        MP.state = (a == "0") and "disabled" or "ok"
        if MP.state == "disabled" then MP.HideChoice() end
        MP.Refresh()
        return
    end
    if cmd == "MSG" then
        local h = SRVMSG[a]
        if h then h(b, c, d, e, f) end
        return
    end
    if cmd == "MODE" then
        if MP.state ~= "disabled" then MP.state = "ok" end
        if a == "ASK" then
            MP.mode = "ask"
            if MP.state ~= "disabled" then
                MP.ShowChoice()
                if not MP.askNotified then
                    MP.askNotified = true
                    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[" .. T("title") .. "]|r " .. T("ask_msg"))
                end
            end
        elseif a == "0" or a == "1" then
            MP.mode = tonumber(a)
            MP.HideChoice()
            if c == "1" then  -- cambio recien hecho (no una simple sincronizacion)
                local text
                if b == "auto" then
                    text = (MP.mode == 1) and T("auto_prog") or T("auto_free")
                else
                    text = (MP.mode == 1) and T("chosen_prog") or T("chosen_free")
                end
                DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[" .. T("title") .. "]|r " .. text)
            end
        else
            MP.mode = nil
        end
        MP.Refresh()
        return
    end
    if MP.state ~= "disabled" then MP.state = "ok" end

    if cmd == "SYNC_START" then
        buffer = {}

    elseif cmd == "SYNC_DATA" and a then
        buffer = buffer or {}
        for key in string.gmatch(a, "[^,]+") do buffer[key] = true end

    elseif cmd == "SYNC_END" then
        db.done  = buffer or {}
        db.phase = tonumber(a)
        buffer   = nil
        synced   = true
        MP.syncKind, MP.syncTime = "synced", date("%H:%M:%S")
        updateSyncText()
        MP.Refresh()

    elseif cmd == "DONE" and a then
        local before = currentPhase()
        db.done[a] = true
        db.phase = tonumber(b) or computePhase(db.done)

        local mapS, diffS = strmatch(a, "^(%d+):(%d+)$")
        local map = tonumber(mapS)
        local name = map and INST_BY_MAP[map] and mapLabel(map, tonumber(diffS) or 0) or a
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[" .. T("title") .. "]|r " .. T("done_msg", name))
        MP.Toast("done", name)

        if db.phase > before then
            if db.phase > #PHASES then
                DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[" .. T("title") .. "] " .. T("all_msg") .. "|r")
                MP.Toast("all", T("all_msg"))
            else
                DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[" .. T("title") .. "] "
                    .. T("unlocked_msg", PH(db.phase, "name")) .. "|r")
                MP.Toast("phase", PH(db.phase, "name"))
            end
        end
        MP.syncKind, MP.syncTime = "updated", date("%H:%M:%S")
        updateSyncText()
        MP.Refresh()
    end
end

------------------------------------------------------------------------
-- EVENTOS Y COMANDOS
------------------------------------------------------------------------
local ef = CreateFrame("Frame")
ef:RegisterEvent("ADDON_LOADED")
ef:RegisterEvent("PLAYER_LOGIN")
ef:RegisterEvent("CHAT_MSG_ADDON")
ef:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if (...) ~= ADDON_NAME then return end
        ModProgresionDB = ModProgresionDB or {}
        db = ModProgresionDB
        db.done  = db.done or {}
        db.angle = db.angle or 200
        if not db.lang then
            local loc = GetLocale()
            db.lang = (loc == "esES" or loc == "esMX") and "es" or "en"
        end

    elseif event == "PLAYER_LOGIN" then
        createUI()
        createMinimapButton()
        MP.Refresh()
        -- Si el servidor no ha enviado datos en unos segundos, los pedimos
        local waited, helloSent = 0, false
        local w = CreateFrame("Frame")
        w:SetScript("OnUpdate", function(s, elapsed)
            waited = waited + elapsed
            if not helloSent and waited >= 2 then
                helloSent = true
                SendChatMessage(".progreso hello", "SAY")   -- silencioso: el servidor marca que tenemos el addon
            end
            if waited >= 8 then
                s:SetScript("OnUpdate", nil)
                if not synced then requestSync() end
            end
        end)

    elseif event == "CHAT_MSG_ADDON" then
        local prefix, msg = ...
        if prefix == PREFIX and msg and db then
            onServerMessage(msg)
        end
    end
end)

SLASH_MODPROGRESION1 = "/progreso"
SLASH_MODPROGRESION2 = "/progresion"
SLASH_MODPROGRESION3 = "/modprog"
SlashCmdList["MODPROGRESION"] = function(arg)
    if not frame then return end
    arg = strlower(strtrim(arg or ""))
    if arg == "sync" then
        requestSync()
    elseif arg == "es" or arg == "en" then
        MP.SetLang(arg)
    elseif arg == "test" then
        MP.ToastTest()
    else
        MP.Toggle()
    end
end
