# Puppy game

A cozy Roblox pet game: adopt a block puppy, keep it fed and happy, teach it tricks and play fetch to earn coins.

Design, version tracker and team board: the shared Claude doc "Puppy game design doc".

## What's in this repo

The game's scripts, laid out the way Roblox Studio holds them:

| File | Studio location | What it does |
| --- | --- | --- |
| `src/ReplicatedStorage/DogConfig.lua` | ReplicatedStorage › DogConfig (ModuleScript) | Breeds, tricks, prices and stat speeds |
| `src/ServerScriptService/DogServer.server.lua` | ServerScriptService › DogServer (Script) | Adopting, following, care, tricks, fetch, shop |
| `src/ServerScriptService/DogData.lua` | ServerScriptService › DogData (ModuleScript) | Coins, items and dog saves |
| `src/ServerScriptService/DogBuilder.lua` | ServerScriptService › DogBuilder (ModuleScript) | Builds the block dogs |
| `src/StarterPlayer/StarterPlayerScripts/DogClient.client.lua` | StarterPlayerScripts › DogClient (LocalScript) | All on-screen UI |

The world (yard, kennel, trail) lives in the Roblox place itself, not in this repo.

`default.project.json` matches this layout, so the repo also works with [Rojo](https://rojo.space) if we start syncing Studio automatically later.

## Branches

- `main` is the version players get.
- New work goes on a branch named after its owner: `nadush/<idea>` or `partner/<idea>`.
- A branch merges into `main` after it passes the playtest checklist in the version tracker.
