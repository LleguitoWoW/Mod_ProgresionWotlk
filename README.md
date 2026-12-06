<div align="center">

# Mod_Progresion

**Progresión por fases de mazmorras y bandas para AzerothCore 3.3.5a, con addon de cliente.**
**Phased dungeon and raid progression for AzerothCore 3.3.5a, with a client addon.**

![AzerothCore](https://img.shields.io/badge/AzerothCore-3.3.5a-blue)
![mod-ale](https://img.shields.io/badge/mod--ale-Lua%20(ALE)-informational)
![Client](https://img.shields.io/badge/WoW%20client-3.3.5a%20(Interface%2030300)-orange)

[Español](#español) · [English](#english)

</div>

---

## Español

### ¿Qué es?

**Mod_Progresion** reparte las mazmorras y bandas de Vanilla, The Burning Crusade y Wrath of the Lich King en **8 fases**. Cada jugador debe completar todo el contenido de una fase para acceder a la siguiente. Se compone de dos partes que se comunican entre sí:

- **Servidor** (`lua_scripts/Mod_Progresion.lua`): script Lua para [mod-ale](https://github.com/azerothcore/mod-ale). Registra las instancias completadas, bloquea la entrada a las que aún no están desbloqueadas y guarda todo en la base de datos.
- **Cliente** (`Interface/AddOns/Mod_Progresion`): addon para WoW 3.3.5a que muestra el progreso, el jefe objetivo de cada instancia y avisa en tiempo real.

### Características

- **8 fases** de progresión (Vanilla → TBC → WotLK), con mazmorras Normal y Heroico separadas.
- **Dos tipos de aventura por personaje**, a elegir al empezar: *con progresión* o *libre* (sin restricciones). Ventana de bienvenida en el addon con explicación y confirmación.
- **Exclusión total de bots**: cualquier cuenta que empiece por `rndbot` (sin distinguir mayúsculas) se ignora. No se registra, no se bloquea y no recibe mensajes.
- **Interruptor global** para activar o desactivar el mod en caliente, con aviso en el addon. El addon también avisa si el script del servidor no está cargado.
- **Caballeros de la Muerte**: si eligen progresión, todo Vanilla se marca como completado y empiezan en TBC.
- **Halls of Reflection** se registra por logro (el Rey Exánime no "muere" en el evento final).
- **Persistencia** en MySQL, con limpieza automática al borrar personajes (evita heredar datos por reutilización de GUID).
- **Addon bilingüe** (español / inglés) con botón de minimapa (calavera), pestañas por expansión y barra de progreso.

### Fases

La fase 1 es de acceso libre. Cada fase siguiente se desbloquea al completar **todo** el contenido de la anterior.

| Fase | Contenido | Instancias | Requisito |
|:---:|---|:---:|---|
| 1 | Vanilla — Mazmorras | 19 | Ninguno |
| 2 | Vanilla — Bandas (MC, BWL, ZG, AQ20, AQ40) | 5 | Completar fase 1 |
| 3 | TBC — Mazmorras Normal | 16 | Completar fase 2 |
| 4 | TBC — Mazmorras Heroico | 16 | Completar fase 3 |
| 5 | TBC — Bandas | 8 | Completar fase 4 |
| 6 | WotLK — Mazmorras Normal | 16 | Completar fase 5 |
| 7 | WotLK — Mazmorras Heroico | 16 | Completar fase 6 |
| 8 | WotLK — Bandas (incluye Onyxia y Naxxramas, de nivel 80) | 8 | Completar fase 7 |

- Una **banda** cuenta como completada con cualquier dificultad (en WotLK se guarda 10N / 25N / 10H / 25H).
- Una **instancia** se marca al morir su jefe final, para todos los jugadores reales del grupo que estén dentro. Dire Maul cuenta con cualquiera de sus tres jefes finales de ala. Halls of Reflection se marca por logro.

### Requisitos

- AzerothCore con [mod-ale](https://github.com/azerothcore/mod-ale) (motor Lua compatible con Eluna). Los scripts se escriben contra la API de ALE.
- Cliente de WoW 3.3.5a (build 12340).
- Playerbots es opcional; si se usa, los bots `rndbot*` quedan excluidos.

### Instalación

**Servidor**

1. Copia `lua_scripts/Mod_Progresion.lua` a la carpeta `lua_scripts`, junto al ejecutable del worldserver (es la ruta por defecto de `ALE.ScriptPath`).
2. Comprueba en `mod-ale.conf` que `ALE.Enabled = 1`.
3. Reinicia el worldserver. Las tablas se crean solas en la base de datos **characters**.
4. En la consola verás `[Mod_Progresion] N entradas de jefes finales registradas.` (73 jefes base más las entradas heroicas y de 25 jugadores que se leen de `creature_template`).

**Cliente**

1. Copia la carpeta `Interface/AddOns/Mod_Progresion` a `World of Warcraft/Interface/AddOns/`.
2. Activa el addon en la pantalla de selección de personaje y abre la ventana con `/progreso` o el botón de la calavera del minimapa.

### Configuración

Opciones al principio de `Mod_Progresion.lua` (tabla `CFG`):

| Opción | Por defecto | Descripción |
|---|:---:|---|
| `ENABLED` | `true` | Estado inicial del mod. Lo guardado con `.progreso on/off` tiene prioridad tras un reinicio. |
| `RECORD_WHEN_DISABLED` | `true` | Con el mod desactivado, sigue registrando las instancias completadas. |
| `DEFAULT_MODE` | `0` | Aventura asignada si el jugador sube de nivel sin elegir (`0` libre, `1` con progresión). |
| `LEGACY_MODE` | `0` | Aventura de los personajes que ya existían al instalar el mod. |
| `NEW_CHAR_MAX_PLAYED` | `120` | Segundos de juego como máximo para considerar nuevo a un personaje sin registro. |
| `DK_SKIP_VANILLA` | `true` | Los Caballeros de la Muerte que eligen progresión reciben todo Vanilla completado. |
| `BOT_PREFIX` | `"rndbot"` | Prefijo de cuenta de los bots ignorados. |
| `GM_BYPASS` | `true` | Los GM con modo GM activo pueden entrar a cualquier instancia. |
| `TELEPORT_MODE` | `"homebind"` | Destino al bloquear: `"homebind"` (punto de hogar) o `"capital"` (Ventormenta / Orgrimmar). |
| `ENFORCE_DELAY` | `1500` | Milisegundos de espera antes de expulsar al jugador. |
| `SYNC_DELAY` | `3000` | Milisegundos tras el login para enviar los datos al addon. |

### Tipo de aventura

| Tipo | Efecto |
|---|---|
| **Con progresión** | Se aplican las fases y el bloqueo de instancias. |
| **Libre** | Sin restricciones. El progreso se sigue mostrando en el addon. |

- **Personaje nuevo:** el addon abre una ventana de dos pantallas. La **1/2** explica el funcionamiento y la **2/2** es el selector, con confirmación porque la elección es definitiva. Mientras no elija, no se le bloquea nada.
- **Sube de nivel sin elegir:** se le asigna `DEFAULT_MODE` (libre por defecto) y se guarda como automático. Se cuenta desde su nivel inicial: un Caballero de la Muerte empieza en 55, así que se le asigna al llegar a 56.
- **Personajes anteriores al mod:** reciben `LEGACY_MODE`. Para dejar a alguien con progresión: `UPDATE character_progresion_mode SET mode = 1 WHERE guid = X;` (efectivo en su siguiente login).
- **Cambios:** solo un GM puede cambiar una elección ya hecha.
- **Con el mod desactivado** no se pregunta ni se asigna nada.

### Comandos

**Jugadores**

| Comando | Descripción |
|---|---|
| `.progreso` | Resumen en el chat y sincronización con el addon. |
| `.progreso sync` | Solo sincroniza el addon. |
| `.progreso status` | Indica si el sistema está activado. |
| `.progreso aventura progresion` / `libre` | Elige el tipo de aventura (una sola vez). |

**GM** (rango 2 o superior)

| Comando | Descripción |
|---|---|
| `.progreso on` / `off` | Activa o desactiva el mod en caliente. |
| `.progreso add <mapId> [dificultad]` | Marca una instancia como completada (útil para pruebas). |
| `.progreso reset` | Borra tu progreso de instancias. |
| `.progreso aventura progresion` / `libre` | Cambia una elección ya hecha. |
| `.progreso aventura reset` | Vuelve a pedir la elección. |

**Consola del worldserver:** `progreso on`, `progreso off`.

**Addon:** `/progreso` (abrir/cerrar), `/progreso sync`, `/progreso es` o `/progreso en` (idioma). Alias: `/progresion`, `/modprog`.

### Base de datos (characters)

| Tabla | Contenido |
|---|---|
| `character_progresion_log` | `guid`, `map_id`, `difficulty` (0 Normal, 1 Heroico; en bandas 0–3) y `completed_at`. |
| `character_progresion_mode` | `guid`, `mode` (1 progresión, 0 libre, `NULL` sin elegir), `start_level` y `source` (`player`, `auto`, `legacy`, `gm`). |
| `mod_progresion_settings` | Estado global activado/desactivado. |

**Limpieza al borrar personajes.** AzerothCore calcula el siguiente GUID a partir del más alto de `characters` al arrancar, así que un personaje nuevo puede reutilizar el GUID de uno borrado. El script elimina sus filas al borrar un personaje, al crear uno y al arrancar el servidor.

### Addon

- Ventana movible con pestañas **Vanilla**, **The Burning Crusade** y **Wrath of the Lich King**, divididas en mazmorras (Normal / Heroico) y bandas.
- Cada instancia sale en verde (completada) o rojo/gris (pendiente), con el **jefe objetivo** a matar.
- Cabecera con la fase actual, barra de progreso y lo que falta para desbloquear la siguiente.
- Actualización en tiempo real al morir un jefe final.
- Avisos cuando el mod está desactivado en el servidor o cuando el script no responde.
- Selector de idioma Español / English.

### Verificar IDs antes de usarlo en producción

El script se ha probado con entornos simulados, **no en un servidor real**. Los IDs de jefes están escritos de memoria. Ejecuta esto en la base **world** y comprueba que los nombres son los esperados:

```sql
SELECT entry, name FROM creature_template WHERE entry IN (11519,3654,639,4275,4829,1716,7800,4421,3977,7358,2748,7267,12201,5709,9019,10363,11501,11486,11496,1853,10440,11502,11583,14834,15339,15727,17536,17377,17942,17882,18344,18373,18096,18473,18708,17798,16808,19220,17977,20912,17881,24664,15690,19044,17257,21212,19622,17968,22917,25315,23954,26723,29120,29311,26632,31134,29306,27978,28923,27656,26861,26533,35451,36502,36658,15990,28860,28859,33288,34564,10184,36597,39863);
```

Para Halls of Reflection se usan los logros **4518** (Normal) y **4521** (Heroico), cuya correspondencia no está comprobada. En el cliente 3.3.5 escribe:

```
/run print(GetAchievementInfo(4518)); print(GetAchievementInfo(4521))
```

Debe salir "The Halls of Reflection" y "Heroic: The Halls of Reflection". Si no, corrige la tabla `ACHIEVEMENTS` del script (`[mapId] = { [dificultad] = idLogro }`).

### Protocolo servidor → cliente

Mensajes con prefijo `MOD_PROG` (`SendAddonMessage`), campos separados por `|`:

| Mensaje | Significado |
|---|---|
| `STATUS\|1` / `STATUS\|0` | Mod activado / desactivado. |
| `SYNC_START`, `SYNC_DATA\|mapa:dif,...`, `SYNC_END\|fase` | Sincronización completa y fase actual. |
| `DONE\|mapa:dif\|fase` | Instancia recién completada. |
| `MODE\|ASK` | El personaje debe elegir aventura. |
| `MODE\|0\|origen` / `MODE\|1\|origen` | Aventura libre / con progresión. Un tercer campo `1` indica cambio recién hecho. |
| `MODE\|?` | Sin elección y sin necesidad de elegir (mod desactivado). |

### Notas técnicas

- `Player:TeleportTo()` recibe el **nombre** de una ubicación de `game_tele`. Para mapa y coordenadas se usa `Player:Teleport(mapId, x, y, z, o)`.
- `player:GetHomebind()` no existe; el punto de hogar se lee de `character_homebind`. Si es Ebon Hold (mapa 609) o no hay hogar, se usa la capital de la facción.
- `BasicFrameTemplateWithInset` es de Cataclysm; en 3.3.5 el addon usa `UIPanelDialogTemplate`.
- En 3.3.5 no existe `RegisterAddonMessagePrefix`; el addon filtra por prefijo en `CHAT_MSG_ADDON`.
- Si cambias a mano `mode` en la base de datos, el adelanto de Vanilla de los Caballeros de la Muerte no se aplica; usa `.progreso aventura progresion`.

### Limitaciones conocidas

- Probado únicamente con entornos simulados.
- Pendiente de comprobar en un servidor real: los IDs de jefes, los IDs de logro de Halls of Reflection y cómo queda el tamaño de la ventana de bienvenida.
- Los nombres de jefes en el addon están en inglés (coinciden con la base de datos).

---

## English

### What is it?

**Mod_Progresion** splits the dungeons and raids of Vanilla, The Burning Crusade and Wrath of the Lich King into **8 phases**. Each player must complete all the content of a phase to access the next one. It has two parts that talk to each other:

- **Server** (`lua_scripts/Mod_Progresion.lua`): a Lua script for [mod-ale](https://github.com/azerothcore/mod-ale). It records completed instances, blocks entry to those not yet unlocked, and stores everything in the database.
- **Client** (`Interface/AddOns/Mod_Progresion`): a WoW 3.3.5a addon that shows progress, the target boss of each instance, and notifies in real time.

### Features

- **8 progression phases** (Vanilla → TBC → WotLK), with Normal and Heroic dungeons kept separate.
- **Two adventure types per character**, chosen at the start: *progression* or *free* (no restrictions). The addon shows a welcome window with an explanation and a confirmation step.
- **Complete bot exclusion**: any account starting with `rndbot` (case-insensitive) is ignored. It is not registered, not blocked and receives no messages.
- **Global switch** to enable or disable the mod on the fly, with an in-addon notice. The addon also warns if the server script is not loaded.
- **Death Knights**: if they choose progression, all of Vanilla is marked as completed and they start in TBC.
- **Halls of Reflection** is tracked through achievements (the Lich King does not "die" in the final event).
- **Persistence** in MySQL, with automatic cleanup when characters are deleted (prevents inheriting data through GUID reuse).
- **Bilingual addon** (Spanish / English) with a minimap button (skull), one tab per expansion and a progress bar.

### Phases

Phase 1 is free access. Each following phase unlocks when **all** content of the previous one is completed.

| Phase | Content | Instances | Requirement |
|:---:|---|:---:|---|
| 1 | Vanilla — Dungeons | 19 | None |
| 2 | Vanilla — Raids (MC, BWL, ZG, AQ20, AQ40) | 5 | Complete phase 1 |
| 3 | TBC — Normal dungeons | 16 | Complete phase 2 |
| 4 | TBC — Heroic dungeons | 16 | Complete phase 3 |
| 5 | TBC — Raids | 8 | Complete phase 4 |
| 6 | WotLK — Normal dungeons | 16 | Complete phase 5 |
| 7 | WotLK — Heroic dungeons | 16 | Complete phase 6 |
| 8 | WotLK — Raids (includes Onyxia and Naxxramas, level 80) | 8 | Complete phase 7 |

- A **raid** counts as completed on any difficulty (in WotLK, 10N / 25N / 10H / 25H are stored).
- An **instance** is marked when its final boss dies, for every real player of the group inside it. Dire Maul counts with any of its three wing final bosses. Halls of Reflection is marked through its achievement.

### Requirements

- AzerothCore with [mod-ale](https://github.com/azerothcore/mod-ale) (Eluna-compatible Lua engine). Scripts are written against the ALE API.
- WoW 3.3.5a client (build 12340).
- Playerbots is optional; if used, `rndbot*` bots are excluded.

### Installation

**Server**

1. Copy `lua_scripts/Mod_Progresion.lua` to the `lua_scripts` folder next to the worldserver executable (the default `ALE.ScriptPath`).
2. Make sure `ALE.Enabled = 1` in `mod-ale.conf`.
3. Restart the worldserver. The tables are created automatically in the **characters** database.
4. The console will print `[Mod_Progresion] N entradas de jefes finales registradas.` (73 base bosses plus the heroic and 25-man entries read from `creature_template`).

**Client**

1. Copy the `Interface/AddOns/Mod_Progresion` folder to `World of Warcraft/Interface/AddOns/`.
2. Enable the addon on the character select screen and open the window with `/progreso` or the minimap skull button.

### Configuration

Options at the top of `Mod_Progresion.lua` (`CFG` table):

| Option | Default | Description |
|---|:---:|---|
| `ENABLED` | `true` | Initial state of the mod. A value saved with `.progreso on/off` takes priority after a restart. |
| `RECORD_WHEN_DISABLED` | `true` | While the mod is disabled, keep recording completed instances. |
| `DEFAULT_MODE` | `0` | Adventure assigned if the player levels up without choosing (`0` free, `1` progression). |
| `LEGACY_MODE` | `0` | Adventure for characters that already existed when the mod was installed. |
| `NEW_CHAR_MAX_PLAYED` | `120` | Maximum seconds played to consider an unregistered character as new. |
| `DK_SKIP_VANILLA` | `true` | Death Knights that choose progression get all of Vanilla completed. |
| `BOT_PREFIX` | `"rndbot"` | Account prefix of the ignored bots. |
| `GM_BYPASS` | `true` | GMs with GM mode on can enter any instance. |
| `TELEPORT_MODE` | `"homebind"` | Destination when blocked: `"homebind"` (hearthstone location) or `"capital"` (Stormwind / Orgrimmar). |
| `ENFORCE_DELAY` | `1500` | Milliseconds to wait before removing the player. |
| `SYNC_DELAY` | `3000` | Milliseconds after login before sending data to the addon. |

### Adventure type

| Type | Effect |
|---|---|
| **Progression** | Phases and instance locking apply. |
| **Free** | No restrictions. Progress is still shown in the addon. |

- **New character:** the addon opens a two-screen window. Screen **1/2** explains how it works and **2/2** is the selector, with a confirmation because the choice is permanent. Nothing is blocked until the player chooses.
- **Levels up without choosing:** `DEFAULT_MODE` is assigned (free by default) and stored as automatic. It counts from the character's starting level: a Death Knight starts at 55, so it is assigned on reaching 56.
- **Characters from before the mod:** they get `LEGACY_MODE`. To put someone on progression: `UPDATE character_progresion_mode SET mode = 1 WHERE guid = X;` (effective on their next login).
- **Changes:** only a GM can change a choice that was already made.
- **With the mod disabled**, nothing is asked or assigned.

### Commands

**Players**

| Command | Description |
|---|---|
| `.progreso` | Chat summary and addon synchronisation. |
| `.progreso sync` | Synchronises the addon only. |
| `.progreso status` | Shows whether the system is enabled. |
| `.progreso aventura progresion` / `libre` | Chooses the adventure type (once). |

**GM** (rank 2 or higher)

| Command | Description |
|---|---|
| `.progreso on` / `off` | Enables or disables the mod on the fly. |
| `.progreso add <mapId> [difficulty]` | Marks an instance as completed (useful for testing). |
| `.progreso reset` | Clears your instance progress. |
| `.progreso aventura progresion` / `libre` | Changes a choice already made. |
| `.progreso aventura reset` | Asks for the choice again. |

**Worldserver console:** `progreso on`, `progreso off`.

**Addon:** `/progreso` (open/close), `/progreso sync`, `/progreso es` or `/progreso en` (language). Aliases: `/progresion`, `/modprog`.

### Database (characters)

| Table | Content |
|---|---|
| `character_progresion_log` | `guid`, `map_id`, `difficulty` (0 Normal, 1 Heroic; raids 0–3) and `completed_at`. |
| `character_progresion_mode` | `guid`, `mode` (1 progression, 0 free, `NULL` not chosen), `start_level` and `source` (`player`, `auto`, `legacy`, `gm`). |
| `mod_progresion_settings` | Global enabled/disabled state. |

**Cleanup on character deletion.** AzerothCore computes the next GUID from the highest one in `characters` at startup, so a new character can reuse the GUID of a deleted one. The script removes its rows when a character is deleted, when one is created, and at server startup.

### Addon

- Movable window with **Vanilla**, **The Burning Crusade** and **Wrath of the Lich King** tabs, split into dungeons (Normal / Heroic) and raids.
- Each instance appears green (completed) or red/grey (pending), with the **target boss** to kill.
- Header with the current phase, a progress bar and what is missing to unlock the next one.
- Real-time update when a final boss dies.
- Warnings when the mod is disabled on the server or when the script does not respond.
- Spanish / English language selector.

### Verify IDs before using in production

The script has been tested only with simulated environments, **not on a real server**. Boss IDs were written from memory. Run this against the **world** database and check that the names are the expected ones:

```sql
SELECT entry, name FROM creature_template WHERE entry IN (11519,3654,639,4275,4829,1716,7800,4421,3977,7358,2748,7267,12201,5709,9019,10363,11501,11486,11496,1853,10440,11502,11583,14834,15339,15727,17536,17377,17942,17882,18344,18373,18096,18473,18708,17798,16808,19220,17977,20912,17881,24664,15690,19044,17257,21212,19622,17968,22917,25315,23954,26723,29120,29311,26632,31134,29306,27978,28923,27656,26861,26533,35451,36502,36658,15990,28860,28859,33288,34564,10184,36597,39863);
```

Halls of Reflection uses achievements **4518** (Normal) and **4521** (Heroic), whose mapping has not been verified. In the 3.3.5 client, type:

```
/run print(GetAchievementInfo(4518)); print(GetAchievementInfo(4521))
```

It should print "The Halls of Reflection" and "Heroic: The Halls of Reflection". If not, fix the `ACHIEVEMENTS` table in the script (`[mapId] = { [difficulty] = achievementId }`).

### Server → client protocol

Messages with the `MOD_PROG` prefix (`SendAddonMessage`), fields separated by `|`:

| Message | Meaning |
|---|---|
| `STATUS\|1` / `STATUS\|0` | Mod enabled / disabled. |
| `SYNC_START`, `SYNC_DATA\|map:diff,...`, `SYNC_END\|phase` | Full synchronisation and current phase. |
| `DONE\|map:diff\|phase` | Instance just completed. |
| `MODE\|ASK` | The character must choose an adventure. |
| `MODE\|0\|source` / `MODE\|1\|source` | Free / progression adventure. A third field `1` means the change was just made. |
| `MODE\|?` | No choice and none needed (mod disabled). |

### Technical notes

- `Player:TeleportTo()` takes the **name** of a `game_tele` location. For a map and coordinates use `Player:Teleport(mapId, x, y, z, o)`.
- `player:GetHomebind()` does not exist; the hearthstone location is read from `character_homebind`. If it is Ebon Hold (map 609) or missing, the faction capital is used.
- `BasicFrameTemplateWithInset` comes from Cataclysm; in 3.3.5 the addon uses `UIPanelDialogTemplate`.
- `RegisterAddonMessagePrefix` does not exist in 3.3.5; the addon filters by prefix in `CHAT_MSG_ADDON`.
- If you edit `mode` by hand in the database, the Death Knight Vanilla head start is not applied; use `.progreso aventura progresion`.

### Known limitations

- Tested only with simulated environments.
- Still to be checked on a real server: boss IDs, the Halls of Reflection achievement IDs, and how the welcome window size looks.
- Boss names in the addon are in English (they match the database).

 ### Screenshots
<img width="594" height="575" alt="1" src="https://github.com/user-attachments/assets/ffc162ec-c14c-4c86-a538-9c4cf677efe1" />
<img width="587" height="572" alt="2" src="https://github.com/user-attachments/assets/3c038be4-5c8e-4d83-ba82-b1491d7ad144" />
<img width="695" height="739" alt="3" src="https://github.com/user-attachments/assets/2ccd0359-fb5b-49b5-9e20-82ea3376de91" />


