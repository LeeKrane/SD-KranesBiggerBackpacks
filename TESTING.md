# SD-KranesBiggerBackpacks tests

Game 0.8.0, Linux Proton, mods enabled: SDCoop, SD-KranesBiggerBackpacks.

Test bags without owning them: Settings > Gameplay > "Debug Menu Enabled?", bind a key to DEBUG MENU under Controls > Others, spawn the bags there.

Dead ends, kept as evidence:
- Growing a live grid by hotkey, rows only: rows persisted after reload only because the server grid had been saved at that size.
- Growing a live grid by hotkey, columns, with the game's expand alone: item slot numbers shifted by one per added column and the occupancy map was cleared. After drop, pick-up, save and reload the new column was lost and items moved or vanished.
- Writing Columns, Rows and SlotIndex directly: widget and server sizes matched and no item moved, but the occupancy array `ContainerSlots` kept the old cell count, so drops into the new cells were rejected.
- Editing only the data asset `ContainerDimensions`: the UI grid stayed vanilla.

Current design: the mod identifies each bag by the set of its grid sizes, expands every vanilla grid through the game's own expand call, moves each item to the cell it already occupied, and rebuilds the per-cell occupancy map from the items' footprints.

| Case | Result |
|---|---|
| Hiker bag, 9 items incl. 2x2 and 1x4 items, 5x7 to 7x10 | passed: occupancy map identical, all items in their cells, 0 mismatches |
| Drag items into the new cells, drop and pick up the bag | passed |
| Save, quit, reload: items and size kept, Ctrl+F8 shows MATCH | passed |
| Automatic migration at game start, bag from an old save | passed (tester report, Ctrl+F8 MATCH for all bag grids) |
| Review fixes (host-only authority, all-grids precheck, pcall after expand, stricter verify): vanilla slot, first start migrates hiker 5x7 to 7x10 and pockets 2x2 to 2x4 with no hotkey; save, restart, Ctrl+F8 MATCH, items as before | passed |
| All 13 bag types spawned with the game debug menu, equipped: migration ok, Ctrl+F8 MATCH on every grid (re-run a few seconds after equipping; right after, the server grid can still read vanilla) | passed |
| Bags nested inside bags (35 grids, 10 items), save, restart, Ctrl+F8 | passed: all MATCH, item count unchanged |
| Co-op, host plus one client: School bag spawned by the host, the client equipped it and filled the new slots, dropped it, the host saw the item; the host picked up the client's bag and saw the item in the new slots; client rejoin | passed (tester report, no log review) |
| Co-op: client with a bag that held items before the migration, other bag types, longer play | not tested |
| Bags matched only by grid-size set: a non-bag container with a 4x5, 4x6 or 5x8 grid could match | not tested, accepted risk |
| Failed migration followed by an autosave could persist a half-done bag | not tested, accepted risk |
| Disabling the mod after bags were grown | not supported: empty all bags first |
| `debug = true` writes `debug:` lines to `UE4SS.log`; `false` writes none | not tested |
