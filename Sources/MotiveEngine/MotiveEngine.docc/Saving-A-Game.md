# Saving a Game

Store a running simulation, and know what can't be restored yet.

## Overview

The engine has no save format of its own. World state is made of public values, so
your game writes them however it likes and builds a new session when it loads.

> Important: An action in progress can't be restored. Sims come back idle and
> choose again on the first step.

### Save the world

Everything you need is in ``SimulationSession/state``: each Sim's motives, posture,
lot, position, and timed buffs, plus households, lots, and relationships. These
types aren't `Codable`, so copy their values into your own save types. IDs are
`Codable`, and each is stored as a plain string.

``ContentHealth`` is `Codable` and can be stored as it is:

@Snippet(path: "savingAGame", slice: "health")

Store the IDs of the loaded packs as well, in
``ContentComposition/loadOrder``, so you can tell the player when one is missing.

### Rebuild the session

When you create the Sims again, leave out their actions:

@Snippet(path: "savingAGame", slice: "sims")

Then build the state and the session as you did for a new game. Both check what
they're given, so a damaged save throws an error rather than loading halfway.

@Snippet(path: "savingAGame", slice: "restore")

Buff rules, the failure policy, and social interactions aren't part of the state.
Pass them to the new session again.

### Change the world

Rebuilding is also how you edit the world. There are no commands for placing an
item, adding a Sim, or moving one to another lot, so make a new
``SimulationState`` with the change and create a session from it. Keep running
actions in that case. They're accepted as long as the item and the interaction
still exist.
