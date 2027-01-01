# Andepzai Hop — local UI remake

Main source: `andepzai_hop.lua` from `vanan2005/hop`, branch `main`.

## What changed

- Added bounded Roblox public-server pagination, JSON/HTTP validation, and source-separated endpoints.
- Rejected malformed, stale, current, or duplicate Job IDs before teleporting.
- Reset failed teleport queue state and fixed the refresh revision leaving the loader busy.
- Added runtime checks for `ReplicatedStorage.Remotes.CommF_`, the character, `Map`, `Enemies`, and `NPCs`.
- Added dynamic Sea 2 and Sea 3 routing using the place IDs already present in the source and the supplied references.
- Added boss selection, weapon auto-equip, movement toward the selected boss, and close-range activation.
- Hardened Yama, Tushita, CDK, Soul Guitar, Temple of Time, and interaction paths against missing instances.
- Kept uncertain game protocol steps visible in the status text instead of treating them as complete.
- Remade the glass/mobile UI with a compact session header, SEA/JOB/LIVE chips, outlined cards, animated navigation, and a visible session log.
- Fixed the first remake's layout collision: the header chips now have their own row, the content cards start below them, and the dark card surfaces are opaque enough to keep text and controls legible over the game.
- Reworked the Hop flow after inspecting the supplied `09_RealKidHop.lua` and the public RealKidHop layout: manual Job ID, Rejoin, random hop, low-player hop, target hop, result selection, scan interval, and Auto Load are now exposed in the UI.
- Added a server-result picker and a visible `Xóa lịch sử` action; clearing history removes the in-session visited-server set and the displayed log.

## RealKid Hop reference

The UI decisions were derived from the supplied `09_RealKidHop.lua` and its `Server`, `Auto Hop`, `Hop Thủ Công`, `Farm`, and `Settings` controls. The public reference loader points to `https://raw.githubusercontent.com/realkidhub/realkid/refs/heads/main/RealKidHop.lua`; its hop-specific controls include manual Job ID, Rejoin, random/low-player server actions, a target dropdown, target-now action, scan pause, selected-server entry, and Auto Load.

The local implementation adapts those interaction patterns to the existing QuantumOnyx/RealKid/Roblox collectors. It does not copy the obfuscated worker or claim that a remote action is valid until the current game runtime confirms it.

## Run

The checked-in GitHub `main` file is the maintained revision. Run it from the repository raw URL, or set `ADZHopScriptUrl` to another URL that serves the same revision:

```lua
getgenv().ADZHopScriptUrl = "https://raw.githubusercontent.com/vanan2005/hop/main/andepzai_hop.lua"
loadstring(game:HttpGet(getgenv().ADZHopScriptUrl))()
```

If `ADZHopScriptUrl` is unset, the script falls back to that same repository URL. Keep `Tự tải lại script` disabled until the raw URL visibly serves the revision you intend to run.

## Verification status

The file passes a local Lua 5.3 parser check with `texluac -p`. That only checks syntax; it does not emulate Roblox services, executor APIs, network responses, teleport callbacks, or the current Blox Fruits server protocol.

The following must still be verified in the game: both API response shapes, `TeleportToPlaceInstance`, `TeleportInitFailed`, Sea travel transitions, `RaceV4Progress`, `TushitaProgress`, `CDKQuest`, `GuitarPuzzleProgress`, every race-specific V3 trial, and the current boss/tool names.

Provenance is kept in the source near `GAME_CONFIG`. Place IDs and endpoint URLs come from the existing GitHub file or the supplied RealKid/Teddy references; no new game offset or undocumented address was added.
