# CS2 scripting notes: standalone cs_script (no workshop map)

Tags used below:

- **[verified]** happened on the author's machine during the session.
- **[docs]** stated by the Source 2 wiki / Valve patch notes, not tested here.
- **[guess]** inferred or untested. Test before relying on it.

---

## 1. What this is

CS2 scripting is JavaScript ("cs_script"). A `point_script` entity runs a compiled script asset. The usual route is a Hammer map or workshop addon. The "standalone" route below loads a script on any official map (for example `de_dust2`) from the console, using loose compiled files in `game\csgo`. Good for practice-map tools, measuring things, debug overlays.

The old Lua-style VScript (`script_help`, `csgo/scripts`) is a different, older system. Do not mix the two.

## 2. Requirements

- CS2 Workshop Tools installed: CS2 settings, "Install Counter-Strike Workshop Tools" = Yes. [docs]
  This provides `game\bin\win64\resourcecompiler.exe`. You do not need to open the tools UI.
- `sv_cheats 1` for `ent_create` (flagged `cheat`) and for `Console.RegisterCheatCommand` commands. [docs]
- Official maps are fine. Since January 2026, community/workshop maps can only run a reduced list of console commands. [docs]

## 3. Load a script on any map (the working recipe)

Console, with the map running and `sv_cheats 1`:

```
ent_create point_script {"cs_script" "cfg/myscript.vjs"}
```

- [verified] The script path is relative to `game\csgo`. The compiled file is `game\csgo\cfg\myscript.vjs_c`. The console name uses `.vjs`.
- [verified] After first placing a compiled file, the game needed a **full restart** before it loaded. A running game does not pick up new or changed compiled files. Restart after each rebuild.
- [verified] Running `ent_create` twice creates two script instances, so every event fires twice. Reload the map to reset.
- [verified] A script lives until the map changes. Run `ent_create` again after a map change.
- Old community trick from the original VScript-JS release used exactly this form with `cfg/` as the folder. [verified: same form still works]

## 4. Compile pipeline

### 4.1 Where source files go

`resourcecompiler.exe` resolves the mod from a path inside `content\`. It cannot compile a file sitting in `game\csgo\cfg`. [verified: fails with `FileExists NULL filename`]

Use an existing addon's content folder. The `cs_script_demo` addon ships with the Workshop Tools and works. [verified]

| Asset | Source location (under `content\csgo_addons\cs_script_demo\`) | Compiled output (under `game\csgo_addons\cs_script_demo\`) | Copy compiled file to (under `game\csgo\`) |
|---|---|---|---|
| Script | `maps\scripts\name.vjs` | `maps\scripts\name.vjs_c` | `cfg\` |
| HUD layout | `panorama\layout\custom_game\name.xml` | `panorama\layout\custom_game\name.vxml_c` | `panorama\layout\custom_game\` |
| HUD style | `panorama\styles\custom_game\name.css` | `panorama\styles\custom_game\name.vcss_c` | `panorama\styles\custom_game\` |

The script and layout copies match the author's working setup. The HUD copy locations are [guess] (see section 8).

### 4.2 Command

```powershell
$cs2 = "D:\SteamLibrary\steamapps\common\Counter-Strike Global Offensive"
& "$cs2\game\bin\win64\resourcecompiler.exe" -f -i "$cs2\content\csgo_addons\cs_script_demo\maps\scripts\name.vjs"
```

Flags [docs]: `-i <file>` input, `-f` force recompile (top-level resource, children, associates), `-fshallow` force only top level, `-r` recurse when using wildcards.

### 4.3 Gotchas hit in the session

- [verified] `-game` takes the **folder** (`...\game\csgo`), not `gameinfo.gi`. Passing the file gives `csgo\gameinfo.gi\gameinfo.gi` errors. Not needed when the input is inside `content\`.
- [verified] `1 skipped` with `due to presence of file with higher-priority extension` means a `.vjs` exists next to your `.js`. The compiler prefers `.vjs`. Keep one source file, named `.vjs`, and delete the stale `.js`.
- [verified] The compiler prints your GPU ("Creating render device for graphics adapter 0 ...") on every run. It is normal. It initializes a render device because it also compiles textures and models.
- [verified] `Leaked KeyValues blocks: N` at the end of a failed run is noise.
- [verified] The summary line `N compiled, M failed, K skipped` is the reliable result. `ERROR:` text in the log means a real failure.
- Read the line above `[FAIL]`. Compile errors include file, line and column.

### 4.4 Build script

The author used a PowerShell script that, for each file: copies it into the addon content folder, removes a stale `.js`, compiles with `-f -i`, checks for `failed` or `ERROR`, copies the output to the `game\csgo` destination, then prints the final full paths and waits for Enter. Parameters: `-Cs2`, `-Src`, `-Addon`, `-NoPause`.

## 5. Script skeleton

```js
import { Instance, Console, Entities, CSHitGroup } from "cs_script/point_script";

// Runs when the entity spawns (top-level code)
Console.Log("[my] loaded");

// Think loop: runs every ~30 ms
Instance.SetThink(() => {
    Instance.SetNextThink(Instance.GetGameTime() + 0.03);
    const controller = Instance.GetAllPlayerControllers()[0];
    const pawn = controller && controller.GetPlayerPawn();
    if (!pawn || !pawn.IsValid()) return;
    // ... per-tick work
});
Instance.SetNextThink(Instance.GetGameTime());

// Events
Instance.OnBulletImpact((e) => { /* e.weapon, e.position, e.hitEntity? */ });
Instance.OnPlayerDamage((e) => { /* e.player, e.damage, e.hitGroup, e.attacker? */ });

// Console commands (work only with sv_cheats 1)
Console.RegisterCheatCommand("my_cmd", (args) => {
    Console.Log(`[my] args: ${args}`);
});
```

Notes:

- `Entities` exported from `cs_script/point_script` is [docs] (listed with `Instance` and `Console`). Verify the import if it errors.
- Aim direction from angles (Source convention): with `p = pitch`, `y = yaw` in radians, forward = `(cos p cos y, cos p sin y, -sin p)`. [guess, standard Source convention]
- Local player: `Instance.GetAllPlayerControllers()[0].GetPlayerPawn()` is fine for single-player practice.
- Distance conversion: 1 unit = 0.0254 m (1 inch) matches the 72-unit player height. Source's older convention is 16 units = 1 ft = 0.01905 m. [guess]
- Wrap risky calls in `try/catch`. A throw inside a callback can silence later ticks.
- Editor tools mode: saving recompiles and reruns top-level code, clears callbacks. Use `Instance.OnScriptReload` for hot reload state. [docs]

## 6. API reference (condensed from the Source 2 wiki)

`[DEP]` deprecated, `[EXP]` experimental. Source: `point_script.d.ts` in `content\csgo_addons\cs_script_demo\maps\scripts\` (also copy it and `tsconfig.json` next to your script for editor autocomplete). [docs]

### 6.1 Modules and objects

- `Instance`: game and event API.
- `Console`: `Log(text)`, `RegisterCheatCommand(name, (args: string) => void)` (cheats only), `ServerCommand(cmd)`, `ClientCommand(slot, cmd)`, `GetConvar{Boolean,Number,String,Vector,QAngle,Color}(name)`, `SetConvar(name, value)`.
- `Entities`: `Spawn([{classname, origin?, angles?, ...keyvalues}]) -> Entity[]` [EXP], `FindByName(name) -> Entity[]`, `FindByClass(class) -> Entity[]`, `FireInput({name, input, value?, caller?, activator?, delay?})`, `ConnectOutput({target, output, callback})`, `DisconnectOutput(id)`.

### 6.2 Instance functions

- Time and loop: `GetGameTime()`, `SetThink(cb)`, `SetNextThink(time)`, `QueueAfterThinks(cb)`, `Delay(seconds) -> Promise`, `OnScriptReload({before?, after?})`.
- Players: `GetAllPlayerControllers() -> CSPlayerController[]`.
- Traces: `TraceLine(cfg)`, `TraceSphere({radius, ...cfg})`, `TraceBox({mins, maxs, ...cfg})`, `TracePlayer(cfg)`, `TraceBullet({start, end, shooter, damage?, rangeModifier?, penetration?}) -> BulletTraceResult[]`.
- Debug drawing (dev environments only): `DebugScreenText({text, x, y, duration?, color?})`, `DebugLine({start, end, duration?, color?})`, `DebugSphere({center, radius, duration?, color?})`, `DebugBox({mins, maxs, duration?, color?})`. Screen text coordinate units are unknown [guess: fractions]. The positional overloads are [DEP].
- Misc: `GetMapName()`, `GetGameMode()`, `GetGameType()`, `IsDedicatedServer()`, `SpawnGrenadeProjectile(cfg)`, `Precache({resources?, entities?})` [EXP], `SetSaveData(str)` / `GetSaveData()` (workshop maps: up to 1 MB, Steam Cloud).
- **[DEP] and avoid:** `Instance.FindEntityByName/ByClass/EntitiesBy*`, `Instance.EntFireAtName/AtTarget`, `Instance.ServerCommand/ClientCommand/Msg`, `Instance.RegisterCheatCommand`, `Instance.ConnectOutput`, `OnBeforePlayerDamage` (replaced by `OnModifyPlayerDamage`), `OnReload`, `OnBeforeReload`. Use `Entities.*` and `Console.*` instead.

### 6.3 Events (`Instance.On...`)

| Event | Payload |
|---|---|
| `OnActivate` | none |
| `OnScriptInput(name, cb)` | `{caller?, activator?}` |
| `OnPlayerConnect / OnPlayerActivate` | `{player: CSPlayerController}` |
| `OnPlayerDisconnect` | `{playerSlot}` |
| `OnPlayerReset` | `{player: CSPlayerPawn}` |
| `OnPlayerTeamChanged` | `{player, oldTeam}` |
| `OnRoundStart / OnBeginRoundRestart` | none |
| `OnRoundEnd` | `{winningTeam, reason}` |
| `OnBomb{PlantStart,PlantAbort,Plant,DefuseStart,DefuseAbort,Defuse,Explode}` | planter / plantedC4 |
| `OnHostage*` | hostage, dropper/attacker |
| `OnModifyPlayerDamage(cb -> {abort?, damage?, damageTypes?, damageFlags?} \| void)` | `{player, damage, damageTypes, damageFlags, hitGroup, inflictor?, attacker?, weapon?}`. Runs after damage is calculated and just before armor and health change. |
| `OnPlayerDamage` | same fields as above. `damage` is the actual health lost after hitgroup and armor. |
| `OnPlayerKill` | `{player, inflictor?, attacker?, weapon?}` |
| `OnPlayerJump / OnPlayerLand` | `{player}` |
| `OnPlayerChat` | `{player?, text, team}` |
| `OnPlayerPing` | `{player, position}` |
| `OnGunFire / OnGunReload` | `{weapon}` |
| `OnBulletImpact` | `{weapon, position, hitEntity?}` |
| `OnWeaponDrop / OnWeaponPickup` | weapon (+ dropper) |
| `OnGrenadeThrow / OnGrenadeBounce` | weapon, projectile |
| `OnKnifeAttack` | `{weapon, attackType}` |
| `OnCustomHudClicked` | `{player, layout, buttonId}` |

Event order assumption used in the session: `OnBulletImpact` fires before `OnPlayerDamage` for the same shot. [guess] With wall penetration, one shot can raise several impacts.

### 6.4 Types and interfaces

- `Vector = {x, y, z}`, `QAngle = {pitch, yaw, roll}`, `Color = {r, g, b, a}` (`ColorArg`: `a` optional). Plain objects with no methods, so write your own distance/length helpers.
- `BaseTraceConfig = {start, end, ignoreEntity?: Entity | Entity[], ignorePlayers?: boolean, traceHitboxes?: boolean}`. Set `traceHitboxes: true` if you need a real hit group on players. [guess: default may hit only the collision shape]
- `TraceResult = {fraction, end, didHit, startedInSolid, normal, hitEntity?, hitGroup?}`.
- Enums: `CSHitGroup` (INVALID=-1, GENERIC, HEAD, CHEST, STOMACH, LEFTARM, RIGHTARM, LEFTLEG, RIGHTLEG, NECK), `CSDamageTypes` (BULLET, BLAST, BURN, HEADSHOT ...), `CSDamageFlags` (IGNORE_ARMOR, PREVENT_DEATH, FORCE_DEATH ...), `CSInputs`.

### 6.5 Entity (all entities)

`IsValid()`, `GetAbsOrigin()`, `GetLocalOrigin()`, `GetAbsAngles()`, `GetAbsVelocity()`, `GetEyePosition()`, `GetEyeAngles()`, `Teleport({position?, angles?, velocity?, angularVelocity?})`, `Move({...})`, `GetClassName()`, `GetEntityName()`, `SetEntityName(n)`, `GetOwner()/SetOwner`, `GetParent()/SetParent`, `GetTeamNumber()`, `GetHealth()/SetHealth`, `GetMaxHealth()/SetMaxHealth`, `IsAlive()`, `IsWorld()`, `GetGroundEntity()`, `TakeDamage(EntityDamage) -> number`, `Kill()`, `Remove()`, `FireInput({input, value?, caller?, activator?, delay?})`.

### 6.6 CSPlayerPawn / CSPlayerController

- Pawn: `GetPlayerController()`, `IsInputPressed/WasInputJustPressed/WasInputJustReleased(CSInputs)`, `SetEyeAngles`, `GetActiveWeapon()`, `FindWeapon(name)`, `GiveNamedItem(name)`, `GetArmor()/SetArmor`, `HasHelmet()`, `IsDucking()`, `IsScoped()`, `Reset()` (full health and ammo), `GetCustomCamera()` [EXP].
- Controller: `GetPlayerPawn()`, `GetPlayerSlot()`, `GetPlayerName()`, `IsBot()`, `IsConnected()`, `JoinTeam(team)`, money getters/adders.

## 7. Custom HUD (`custom_hud_layout`) [EXP]

Added in the 2026-08-24 update. Lets scripts show real UI. Panorama XML layout plus CSS. No client-side scripting or events. State survives tools-mode reloads.

### 7.1 Layout rules

- Elements and attributes: `Panel` (id, class, hittest), `Label` (id, class, hittest, text), `Image` (id, class, hittest, src), `Button` (id, class). [docs]
- Files go under `panorama/layout/custom_game` (XML) and `panorama/styles/custom_game` (CSS). The folder name `custom_game` matters. [docs]
- **The outermost panel must not have an `id`.** Compiler error: `Found root panel with 'id' attribute, which is not permitted.` Put a plain wrapper panel first and give ids to its children. [verified]
- Stylesheet include: `<include src="s2r://panorama/styles/custom_game/name.vcss_c" />` inside `<styles>`. [guess: copied from Panorama convention, not yet confirmed in game]
- Labels take text from dialog variables: `text="{s:variable}"`. Labels take plain text only (no HTML). [docs, community]
- Because layouts are fixed, build a slot for everything you might show (for example 20 bar segments) and toggle classes from the script.
- CSS classes the game sets on an ancestor: `HUD_TEAMINTRO_VISIBLE`, `HUD_BUYMENU_VISIBLE`, `HUD_SCOREBOARD_VISIBLE`. [docs]

Minimal layout:

```xml
<root>
  <styles><include src="s2r://panorama/styles/custom_game/my_hud.vcss_c" /></styles>
  <Panel class="wrap" hittest="false">
    <Panel id="my_root" class="my_root Hidden" hittest="false">
      <Label id="line_a" class="line" text="{s:line_a}" hittest="false" />
    </Panel>
  </Panel>
</root>
```

### 7.2 Spawning the entity from the console

```
ent_create custom_hud_layout {"layout" "panorama/layout/custom_game/my_hud.xml" "targetname" "my_hud"}
```

- Use the **`.xml` source name**. `.vxml` fails with `[custom_hud] Layout xml is an invalid resource name`. [verified error; the `.xml` fix comes from a community HUD addon's docs and is not yet confirmed in game]
- Hammer docs write the property as `.vxml`. The runtime wants `.xml` when spawned this way. [guess]

### 7.3 Driving it from the script

```js
const hud = Entities.FindByName("my_hud")[0];       // CustomHudLayout entity
hud.SetDialogVariableString("line_a", "line_a", "Hello");   // (panelId, variableName, value)
hud.SetHasClass("my_root", "Hidden", false);               // show/hide via CSS class
```

Methods [docs]: `SetHasClass(panelId, class, has?)`, `SetHasClassForPlayer(slot, ...)`, `SetDialogVariableString(panelId, var, value)`, `SetDialogVariableStringForPlayer(slot, panelId, var, value?)`, `SetInputCaptureEnabled(slot, bool)`, `IsInputCaptureEnabled(slot)`, `Reset()`, `ResetForPlayer(slot)`.

Community convention: name the dialog variable after the label id and pass the label id as `panelId`. [guess: used in the author's script, not yet confirmed]

Only send changed values (cache the last string per label) to avoid spamming updates every tick.

## 8. Open questions (test these first when something breaks)

1. Does a loose `dist_hud.vxml_c` in `game\csgo\panorama\layout\custom_game\` load, or does the layout need `Instance.Precache` or a map reference? A community HUD addon notes its plugin precaches the compiled `.vxml` itself.
2. Does `ent_create custom_hud_layout` work on an official map at all?
3. Is the `panelId` in `SetDialogVariableString` the label or the layout root?
4. Is `DebugScreenText` drawn in retail CS2 at all, and are x/y fractions or pixels?
5. Does `GetHealth()` inside `OnPlayerDamage` already include the damage?
6. Default behavior of traces on players without `traceHitboxes: true`.

## 9. Idea bank (not built)

- **Health bar and damage numbers near the target.** There is no documented world-to-screen. Options: a segmented bar plus popup in the HUD layout near the screen center; `DebugLine` bars in world space above the target (dev only); `point_worldtext` spawned with `Entities.Spawn([{classname: "point_worldtext", origin, message, ...}])` and moved each tick, rotated to face the player. [all guess]
- `Instance.TraceBullet` simulates a bullet with penetration and returns every impact, useful for wall-bang measurements.
- `OnModifyPlayerDamage` can change or abort damage. Handy for damage-test sandboxes.

## 10. Sources

- Source 2 wiki, cs_script intro: https://www.source2.wiki/Scripting/Counter-Strike%202/cs_script/introduction
- Source 2 wiki, API function list: https://www.source2.wiki/Scripting/Counter-Strike%202/cs_script/functionList?game=cs2
- Source 2 wiki, trace example: https://www.source2.wiki/Scripting/Counter-Strike%202/cs_script/examples/trace
- Source 2 wiki, Resource Compiler: https://www.source2.wiki/EngineTools/ResourceCompiler
- Source 2 wiki, installing Workshop Tools: https://www.source2.wiki/Basics/installS2Sdk
- Valve Developer Community, Hello Gordon (first cs_script): https://developer.valvesoftware.com/wiki/Counter-Strike_2_Workshop_Tools/Scripting/Hello_Gordon
- CS2 patch notes, 2026-08-24 (custom_hud_layout): https://steamdb.info/patchnotes/24916958/
- CS2 patch notes, 2026-02-25 (OnModifyPlayerDamage, hitgroup): https://op.gg/cs2/news/526495084411093117
- Community HUD addon (`.xml` layout name, label variables): https://github.com/z4lab/z4lab-custom-ui
- typestrikelib (HUD slots, `{s:var}`): https://github.com/marKEYfrfx/typestrikelib
- Console commands reference: https://cs2.poggu.me/dumped-data/command-list/