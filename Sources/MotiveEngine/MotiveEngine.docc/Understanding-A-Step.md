# Understanding a Simulation Step

Learn what happens in a step, what comes back, and what happens when one fails.

## Overview

``SimulationSession/step(bySeconds:commands:)`` is the only way a session
changes. It takes an amount of simulated time and any commands, and returns a
``SimulationStepResult``. The session never reads a clock, so you decide how real
time maps to simulated time, and pausing means not calling it.

### Phases

Every step runs in the same order, listed in
``SimulationPhasePlan/standardOrder``:

1. Your commands are applied, in the order you gave them.
2. Motives decay.
3. Buffs apply to the decayed motives.
4. Each idle Sim is offered interactions, and free will picks one.
5. Each Sim with an action that isn't next to its target moves one tile.
6. Actions whose Sim has arrived advance and apply their effects.
7. The result reports everything that happened.

Within a phase, Sims take their turn in ID order. The same state and the same
commands always produce the same result, which makes replays and tests
straightforward.

### Choose a step length

Time-based effects scale with `bySeconds`, but movement doesn't: a Sim walks one
tile per step, however long the step is. The step length therefore sets walking
speed. Two steps of half a second move a Sim twice as far as one step of a full
second.

Pick one length and keep it. To run faster, take more steps rather than longer
ones.

> Note: A step of zero seconds is valid. It applies commands, and Sims can still
> choose actions and move.

### Send commands

Pass player requests as ``SimulationCommand`` values:

@Snippet(path: "steppingASession", slice: "command")

A Sim that already has an action must be freed first. Send
``SimulationCommand/cancelInteraction(simID:)`` before the new request, in the
same step. Cancelling also stops free will from choosing for that Sim until the
next step.

### Handle errors

A step either succeeds completely or changes nothing. If one command is invalid,
the step throws, no time passes, and none of the other commands apply:

@Snippet(path: "steppingASession", slice: "rejected")

``SimulationSessionError`` tells you which Sim or item was at fault. Drop the bad
command and step again.

A script that fails is different. It fails one action, not the step. See
<doc:Loading-Content-Packs#Broken-scripts>.

### Follow actions

An ``InteractionActionState`` begins when a Sim commits to an interaction,
including the walk there. Its elapsed time starts counting once the Sim arrives.
Each change arrives as an ``SimulationEvent/actionChanged(simID:action:)`` event:

@Snippet(path: "steppingASession", slice: "actions")

Stopping early doesn't undo anything. A Sim interrupted halfway through a snack
keeps the half it ate.

An item serves ``ItemDefinition/interactionCapacity`` Sims at once, and a Sim
still on its way counts as one of them. If other Sims are standing on every tile
next to the item, the Sim waits. If nothing but furniture is in the way, the
action fails.

An interaction can require a posture, but a session never changes one yet. A Sim
keeps the ``SimStateData/posture`` it was created with.

### Read the result

Use ``SimulationStepResult/events`` to react to changes and
``SimulationStepResult/snapshot`` to draw the whole world. Snapshots list
everything in ID order.

``SimulationEvent`` may gain cases as the engine grows. Give your `switch` a
`default` case unless you want the compiler to point out new ones.

### Concurrency

A session is a `Sendable` value with no locking of its own. Keep it in one place,
such as an actor, and send its results to your interface.
