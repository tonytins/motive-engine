# Adding Motive Engine to a Game

Add the package, build a small world, and watch a Sim get a snack.

## Overview

This guide builds the smallest simulation worth running: one hungry Sim, one
lot, and one fridge. You need Swift 6.3 or later on macOS or Linux.

### Add the package

There are no tagged releases yet, so depend on the `main` branch. Commit your
`Package.resolved` to stay on the same revision until you choose to update.

```swift
dependencies: [
    .package(url: "https://github.com/tonytins/motive-engine.git", branch: "main"),
],
targets: [
    .executableTarget(name: "MyGame", dependencies: [
        .product(name: "MotiveEngine", package: "motive-engine"),
    ]),
]
```

### Name things

Sims, lots, items, and interactions each have their own ID type. All of them are
a ``StringIdentifier``, whose initializer returns `nil` for empty text. A small
helper turns that into an error:

@Snippet(path: "firstSimulation", slice: "identifiers")

IDs also decide the order of work. Sims are processed in ID order, and ties
between equally good choices are broken by ID. Keep them stable between runs.

### Describe the content

An ``ItemDefinition`` describes a kind of item, and an ``InteractionDefinition``
describes something a Sim can do with it. What an interaction advertises and
what it does are separate values. Free will looks only at the first.

@Snippet(path: "firstSimulation", slice: "content")

Once you have more than a few items, move them into files. See
<doc:Loading-Content-Packs>.

### Build the world

The world is made of values too. ``SimulationState`` checks them against each
other, so a Sim can't stand outside its lot or share a tile with another Sim.

@Snippet(path: "firstSimulation", slice: "world")

### Create a session

Decay rates set how quickly needs build up, in points per second. The engine has
no defaults, because the right pace depends on your game's clock.

@Snippet(path: "firstSimulation", slice: "session")

### Run it

@Snippet(path: "firstSimulation", slice: "loop")

Nobody told Bob to eat. Free will noticed that hunger was his most rewarding need
to fix, walked him over, and ran the interaction:

```text
bob walks to 1, 3
bob walks to 2, 3
bob walks to 3, 3
bob finished: Have a Snack
```

## Next Steps

- <doc:Understanding-A-Step> covers the order of events, player commands, and
  errors.
- <doc:Motives-And-Free-Will> explains how a Sim picks what to do.
- The [NewbieHouse example](https://github.com/tonytins/motive-engine/tree/main/Examples/NewbieHouse)
  puts every system together in a terminal program.
