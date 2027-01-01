# Andepzai Hop — local UI remake

Main source: `andepzai_hop.lua` from `vanan2005/hop`, branch `main`.

## What changed

- Added bounded Roblox public-server pagination, JSON/HTTP validation with retry handling, and source-separated endpoints.
- Added response unwrapping for array, envelope, and dictionary-shaped server lists.
- Added QuantumOnyx `QO40...` token handling and RealKid `REALKID_...` discovery with strict opaque-token gating.
- Rejected malformed, stale, current, or duplicate server identifiers before hopping.
- Added the RealKid target query table for all 13 configured event groups instead of treating aliases as UUIDs.
- Matched the supplied RealKid join order: resolve an opaque token to a validated UUID first, call `ReplicatedStorage.__ServerBrowser:InvokeServer("teleport", uuid)`, then use `TeleportService:TeleportToPlaceInstance` only as a validated-UUID fallback. Opaque tokens are never sent directly to either remote.
- Reset failed teleport queue state and fixed the refresh revision leaving the loader busy.
- Added runtime checks for `ReplicatedStorage.Remotes.CommF_`, the character, `Map`, `Enemies`, and `NPCs`.
- Added dynamic Sea 2 and Sea 3 routing using the place IDs already present in the source and the supplied references.
- Added boss selection, weapon auto-equip, movement toward the selected boss, and close-range activation.
- Hardened Yama, Tushita, CDK, Soul Guitar, Temple of Time, and interaction paths against missing instances.
- Kept uncertain game protocol steps visible in the status text instead of treating them as complete.
- Remade the glass/mobile UI with a compact session header, SEA/JOB/LIVE chips, outlined cards, animated navigation, a visible session log, dedicated server cards, icon tiles, and a separate `Vào` action like the supplied RealKid/Teddy layout.
- Reorganized the main shell into separate `Máy chủ`, `Auto Hop`, `Vật phẩm`, `Boss`, `Nhiệm vụ`, `Hop thủ công`, `More`, and `Cài đặt` tabs; desktop uses a RealKid-style sidebar and mobile uses a two-row icon tab rail.
- Replaced the previous text-only navigation glyphs with the icon assets referenced by the supplied `04_MainUI_UINIU.lua`, while keeping a text fallback when an asset cannot load.
- Added a functional `getInventory` panel with bounded item rendering, item metadata, a refresh action, and shared weapon selection for the boss and quest panels.
- Split the old combined equipment page into equipment/inventory, boss controls/status, quest selection/details, quick actions, and session history cards instead of stacking unrelated controls in one panel.
- Added `More` actions for server refresh, random hop, lowest-player hop, Job ID copy, rejoin, history clearing, and opening settings; settings now also exposes immediate save and UI reset actions.
- Fixed the PC/mobile button collision shown in the previous capture: button text now renders in a dedicated label with a reserved icon column, so icon tiles cannot cover or split the text when the label changes at runtime.
- Kept the responsive shell split explicit: PC uses the full sidebar layout, mobile uses the two-row tab rail and stacked card pairs, with the same button callbacks and state labels on both layouts.
- Fixed the first remake's layout collision: the header chips now have their own row, the content cards start below them, and the dark card surfaces are opaque enough to keep text and controls legible over the game.
- Reworked the Hop flow after inspecting the supplied `09_RealKidHop.lua` and the public RealKidHop layout: manual Job ID, Rejoin, random hop, low-player hop, target hop, result selection, scan interval, and Auto Load are now exposed in the UI.
- Added a server-result picker and a visible `Xóa lịch sử` action; clearing history removes the in-session visited-server set and the displayed log.

## RealKid Hop reference

The UI decisions were derived from the supplied `09_RealKidHop.lua`, `04_MainUI_UINIU.lua`, and `05_MenuHopUI_RedzV5.luau` artifacts and their `Server`, `Auto Hop`, `Hop Thủ Công`, `Farm`, `More`, and `Settings` controls. The public reference loader points to `https://raw.githubusercontent.com/realkidhub/realkid/refs/heads/main/RealKidHop.lua`; its hop-specific controls include manual Job ID, Rejoin, random/low-player server actions, a target dropdown, target-now action, scan pause, selected-server entry, clear history, and Auto Load. Teddy's supplied server browser uses the Roblox public-server cursor API, filters full/current servers, sorts by player count and ping, and joins through `ReplicatedStorage.__ServerBrowser`.

The local implementation adapts those interaction patterns to the existing QuantumOnyx/RealKid/Roblox collectors. QuantumOnyx's public collector attempts to decode `QO40...` to a UUID and joins through `ReplicatedStorage.__ServerBrowser`. The supplied RealKid artifact uses an opaque `REALKID_...` identifier; its devirtualized flow calls `Crypto_DecodeAndValidateToken` before `Hop_TeleportToJobId`, and that function calls `__ServerBrowser:InvokeServer("teleport", jobId)`. The supplied standalone artifact does not contain a verified working resolver body, so the maintained script requires `getgenv().RealKidDecryptHopToken` to return a UUID and visibly stops the join if that resolver is absent. It does not pretend the opaque token is a UUID or try the unrelated `CommF_` remote.

## Run

The checked-in GitHub `main` file is the maintained revision. Run it from the repository raw URL, or set `ADZHopScriptUrl` to another URL that serves the same revision:

```lua
getgenv().ADZHopScriptUrl = "https://raw.githubusercontent.com/vanan2005/hop/main/andepzai_hop.lua"
loadstring(game:HttpGet(getgenv().ADZHopScriptUrl))()
```

If `ADZHopScriptUrl` is unset, the script falls back to that same repository URL. Keep `Tự tải lại script` disabled until the raw URL visibly serves the revision you intend to run.

## Verification status

The file passes a local Lua 5.3 parser check with `texluac -p`. That only checks syntax; it does not emulate Roblox services, executor APIs, network responses, teleport callbacks, or the current Blox Fruits server protocol.

The following must still be verified in the game: QuantumOnyx UUID acceptance through `ReplicatedStorage.__ServerBrowser`, whether the current QuantumOnyx `QO40...` format decodes on the target client, the exact RealKid token resolver at `getgenv().RealKidDecryptHopToken`, the `__ServerBrowser` UUID join, the bounded six-page Roblox server response shape, `TeleportInitFailed`, Sea travel transitions, `RaceV4Progress`, `TushitaProgress`, `CDKQuest`, `GuitarPuzzleProgress`, every race-specific V3 trial, and the current boss/tool names.

Provenance is kept in the source near `GAME_CONFIG`. Place IDs and endpoint URLs come from the existing GitHub file or the supplied RealKid/Teddy references; no new game offset or undocumented address was added.
