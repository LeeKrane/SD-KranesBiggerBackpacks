# SD-KranesBiggerBackpacks tests

Game 0.8.0, Linux Proton, mods enabled: SDCoop, SD-KranesBiggerBackpacks.

Test bags without owning them: Settings > Gameplay > "Debug Menu Enabled?", bind a key to DEBUG MENU under Controls > Others, spawn the bags there.

Dead ends, kept as evidence:
- Growing a live grid by hotkey, rows only: rows persisted after reload only because the server grid had been saved at that size.
- Growing a live grid by hotkey, columns, with the game's expand alone: item slot numbers shifted by one per added column and the occupancy map was cleared. After drop, pick-up, save and reload the new column was lost and items moved or vanished.
- Writing Columns, Rows and SlotIndex directly: widget and server sizes matched and no item moved, but the occupancy array `ContainerSlots` kept the old cell count, so drops into the new cells were rejected.
- Editing only the data asset `ContainerDimensions`: the UI grid stayed vanilla.

- v0.2 with nested bags: the game's player load rebuilds each bag grid at the data asset size and keeps the saved slot number. A Small Survival bag at slot 24 of a 6x8 Coyote grid landed on another cell of the 7x14 grid, overlapped a Military bag and was deleted. Bags outside the player inventory (vehicles, storage) kept vanilla server grids under an enlarged screen, so some cells could not be used.

Current design: bags are identified by their data asset. Before the player load, the saved bag grids are rewritten to the new size, keeping each item's column and row. Bags in every other container are grown through the game's own expand call a few seconds after a load and then every 15 seconds for unchecked containers; each item moves to the cell it already occupied, and the per-cell occupancy map is rebuilt from the items' footprints.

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
| Failed migration followed by an autosave could persist a half-done bag | not tested, accepted risk |
| Disabling the mod after bags were grown | not supported: empty all bags first |
| v0.3, save from v0.2 or vanilla: Coyote holding 2 Military and 1 Small Survival bag, in the player inventory and in a buggy trunk, first load | passed: all 4 bags kept with contents, Small Survival at the same column and row, trunk bags grown about 12 s after load; repeated 3 times, once with the inventory opened during the migration |
| v0.3: save after that migration, restart, reload | passed (same run): no second resize, all bags and items kept |
| v0.3: open the inventory after migration and keep it open for 3 minutes | passed (same run) |
| v0.3: first load repeated with the final build | passed: all bags kept, trunk bags grown, no `error:` lines in `UE4SS.log` |
| v0.3: co-op client restoring its own inventory (`SERVER_LoadSaveDataFromClientSide`) | not tested |
| `debug = true` writes `debug:` lines to `UE4SS.log`; `false` writes none | passed (same run) |
