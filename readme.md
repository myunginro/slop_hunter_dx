# SLOP HUNTER DX

Co-op fortress FPS about the last people who remember life before AI. This game is a slop app.

Open the folder in Godot 4.8 and press Play, or run `godot --path .`

Everything in the game is listed in [CONTENT.md](CONTENT.md). Add your own ideas to [IDEAS.md](IDEAS.md), and places and maps to [MAPS.md](MAPS.md).

See [DESIGN.md](DESIGN.md) for the plan. Co-op uses UDP port 19990 on the host.

Benchmark: `godot --path . -- --bench --secs=25`

After changing items, builds, enemies or unlocks, refresh the content list: `godot --headless --path . -s res://tools/catalog.gd`
