# Connecting Wants and Fears to a Session

Add the library, give a Sim a board, and keep it up to date as the game runs.

## Overview

Add the second product next to `MotiveEngine`:

```swift
.product(name: "MotiveEngineSWAF", package: "motive-engine"),
```

### Write a catalog

A ``WantFearCatalog`` holds every entry a Sim might roll. Each has a trigger that
fulfills it:

@Snippet(path: "aspirationBoard", slice: "catalog")

You can keep the same content in XML and load it with
``WantFearCatalog/init(xmlData:)``. The
[modding guide](https://github.com/tonytins/motive-engine/blob/main/docs/modding.md#wants-and-fears)
describes the format. Content packs don't load these catalogs, so read the file
yourself.

### Create a state for each Sim

@Snippet(path: "aspirationBoard", slice: "state")

A new board is empty until you roll it. After that, you decide when to reroll,
such as each time the Sim wakes up.

### Observe each step

After a step, pass its events and the Sim's current motives to
``AspirationSystem/observe(_:events:catalog:motives:)``:

@Snippet(path: "aspirationBoard", slice: "observe")

Don't drop the commands. Fulfilling a want can grant the profile's
``AspirationProfile/fulfillmentBuff``, and it reaches the Sim only when you pass
``AspirationUpdate/commands`` to the next step.

Interaction triggers match only the Sim who performed the action. In a social
interaction, the target's board isn't affected.

### Report what the engine can't see

Promotions, birthdays, and first kisses are your game's business. Report them by
name:

@Snippet(path: "aspirationBoard", slice: "report")

### Handle errors

Every operation returns a new state and leaves the one you passed in alone. If it
throws, keep the old state and carry on.

### Save and restore

The parts of an ``AspirationState`` are public, and its initializer accepts all of
them, so you can store them in your own format.

> Important: The random generator's progress isn't readable. Supply a seed when you
> restore a state. Reusing the original one starts its sequence of draws over, so
> choose a new seed and save that instead.
