# robdogs

A cozy Roblox pet game: adopt a block puppy, keep it fed and happy, teach it tricks and play ball to earn coins. The camera stays in your puppy's room; you play with buttons and by dragging to pet.

Design, version tracker and team board: the shared Claude doc "Puppy game design doc".

## What's in this repo

The game's scripts, laid out the way Roblox Studio holds them:

| File | Studio location | What it does |
| --- | --- | --- |
| `src/ReplicatedStorage/DogConfig.lua` | ReplicatedStorage › DogConfig (ModuleScript) | Breeds, tricks, prices and stat speeds |
| `src/ServerScriptService/DogServer.server.lua` | ServerScriptService › DogServer (Script) | Rooms, the dog's behavior, petting, buttons, tricks, ball, shop |
| `src/ServerScriptService/DogData.lua` | ServerScriptService › DogData (ModuleScript) | Coins, items and dog saves |
| `src/ReplicatedStorage/DogBuilder.lua` | ReplicatedStorage › DogBuilder (ModuleScript) | Builds the block dogs (also used for the adopt-screen previews) |
| `src/ServerScriptService/RoomBuilder.lua` | ServerScriptService › RoomBuilder (ModuleScript) | Builds each player's room and its camera spot |
| `src/StarterPlayer/StarterPlayerScripts/DogClient.client.lua` | StarterPlayerScripts › DogClient (LocalScript) | All on-screen UI |

Rooms are built by script when a player joins, so the place itself needs no models.

`default.project.json` matches this layout, so the repo also works with [Rojo](https://rojo.space) if we start syncing Studio automatically later.

## Branches

- `main` is the version players get.
- New work goes on a branch named after its owner: `lor/<idea>` or `rach/<idea>`.
- A branch merges into `main` after it passes the playtest checklist in the version tracker.
