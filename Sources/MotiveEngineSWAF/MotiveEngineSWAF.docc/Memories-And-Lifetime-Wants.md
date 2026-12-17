# Memories and Lifetime Wants

Record what mattered to a Sim, and count it toward one long-term goal.

## Overview

A ``SWAFMemory`` is something notable that happened to a Sim. A lifetime want is a
goal measured by those memories. Nothing is recorded automatically: your game
decides what's worth remembering.

### Define a goal

@Snippet(path: "lifetimeGoals", slice: "catalog")

### Choose it

A Sim has one lifetime want at a time, separate from the board:

@Snippet(path: "lifetimeGoals", slice: "select")

Tags only recommend goals. Use
``WantFearCatalog/recommendedLifetimeWants(for:)`` to show good matches first, and
let the player pick any of them.

Pass a target to make a goal personal. Only memories that involve that Sim or item
count then.

### Record memories

@Snippet(path: "lifetimeGoals", slice: "record")

Give each memory an ID that is unique for that Sim. Recording the same ID twice
throws, which protects you from counting something twice.

``AspirationSystem/recordMemory(_:in:)`` also records a memory, but doesn't check
the goal. Use the ``LifetimeWantSystem`` version when you want to know the moment a
goal is reached.

Recording a memory doesn't fulfill wants on the board. If a moment matters to both,
report it as a game event too.

### Show progress

@Snippet(path: "lifetimeGoals", slice: "progress")

Progress is counted from the whole history every time, so memories from before the
goal was chosen count too. Choosing a goal the Sim has already met completes it
right away.

A completed goal stays selected until you choose another.

### Related wants

A want on the board earns 50% more reward points when its game event is the one the
lifetime want counts, and its target matches the goal's target if there is one. The
bonus doesn't apply to fears or to the aspiration bar.
