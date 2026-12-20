# Test

## Coins leaderboard

`ServerScriptService/Script.lua` creates a `leaderstats` folder with a `Coins`
IntValue for each player after their data loads. The separate
`ServerScriptService/CoinsDataStore.lua` script handles loading and saving.
Coins start at 0 for new players and are saved in the `PlayerCoins_v1`
DataStore every two minutes, when a player leaves, and when the server shuts
down. Keep both scripts in ServerScriptService. If the data cannot be loaded, the player is asked to
rejoin instead of risking an overwrite with 0.

Award coins from a **server** script, for example:

```lua
local leaderstats = player:WaitForChild("leaderstats")
local coins = leaderstats:WaitForChild("Coins")
coins.Value += 10
```

Publish the experience before testing DataStores. In Studio, enable **Game
Settings > Security > Enable Studio Access to API Services** to test saving;
Studio can access the same DataStore as the live experience, so use a separate
test experience if needed. Coins should only be changed by trusted server code.

## Driveable car

`ServerScriptService/Car.lua` creates one drivable car when the server starts.
It spawns beside a SpawnLocation (or near the origin if there isn't one). In
Play mode, sit in the driver's seat and use the normal vehicle controls:
W/S to accelerate and reverse, A/D to steer. Mobile and gamepad users can use
Roblox's vehicle controls. Keep the script in ServerScriptService and make sure
the spawn area has a flat floor and enough room for the car.

## Grow taller

`ServerScriptService/GrowTaller.lua` makes each player's character grow taller
once per second. It increases `BodyHeightScale` by 0.05 each time; change
`GROWTH_PER_SECOND` in the script to adjust the rate. Growth starts over when
the player respawns. This requires R15 avatars with automatic scaling enabled;
standard R6 avatars do not have the scale value.
