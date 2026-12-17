# Loading Content Packs

Load your game's content and players' mods the same way, and cope with broken ones.

## Overview

A content pack is a folder with a manifest, and usually some items and scripts.
Your base game, its expansions, and mods all use the same format, so anything you
can define, a mod can too.

This guide covers the game's side. For the files themselves, follow
<doc:Creating-Content> or the
[modding guide](https://github.com/tonytins/motive-engine/blob/main/docs/modding.md).

### Load each pack

@Snippet(path: "contentPacks", slice: "load")

Loading compiles every script the pack's items name. A
``ContentPackError/invalidFile(_:path:reason:)`` error names the file and what's
wrong with it, so show it to the player or log it for the mod's author.

To read packs from somewhere other than a folder, conform to ``ContentSource``.
``DirectoryContentSource`` refuses paths that leave the pack's folder, and yours
should do the same.

### Compose them

``ContentComposer`` combines the packs into one catalog. You choose the order, and
the composer moves a pack only when one of its dependencies has to come first.

@Snippet(path: "contentPacks", slice: "compose")

An item written as `fridge` in the pack `base` becomes `base:fridge`. A pack can
replace another pack's item by using its full ID, but only if its manifest lists
the override. When two packs replace the same item, the later one wins and
``ContentComposition/conflicts`` reports it.

### Furnish a lot

A ``LotLayout`` is a starting point: a lot's size, its items, its Sims, and their
relationships.

@Snippet(path: "contentPacks", slice: "layout")

With ``MissingContentPolicy/skip``, items from packs that aren't installed are left
off and listed in the result. The default, ``MissingContentPolicy/reject``, throws
instead. A layout isn't a save file. See <doc:Saving-A-Game> for that.

### Start the session

Create the session from the composition, not from its catalog. The composition
knows which pack owns each item, which is what allows a whole pack to be turned
off.

@Snippet(path: "contentPacks", slice: "session")

### Broken scripts

A script can compile and still fail while the game runs. That never stops a step.
The action fails, free will tries its next idea, and the session keeps count
according to its ``ScriptFailurePolicy``:

1. After a failure, free will leaves the interaction alone for a cooldown. A
   player can still ask for it. One success clears the count.
2. After several failures in a row, the script is turned off. The interaction
   carries on with its written effects, or is turned off too if it has none.
3. When enough of a pack's interactions break, the pack is turned off, along with
   every pack that depends on it. Its items stay on the lot and offer nothing.

By default that means a 60-second cooldown, three failures, and three broken
interactions. Each stage has an event:

@Snippet(path: "contentPacks", slice: "health")

Content that was turned off stays off until you send a command, so ask the player
first:

@Snippet(path: "contentPacks", slice: "enable")

The record is in ``SimulationSession/contentHealth``. Save it with the game, or a
broken mod gets a fresh start every time the game loads.
