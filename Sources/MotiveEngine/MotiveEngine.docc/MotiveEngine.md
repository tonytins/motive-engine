# ``MotiveEngine``

Build deterministic, needs-driven life simulations from render-agnostic state and systems.

## Overview

Motive Engine separates reusable definitions from changing world state. Motives,
items, interactions, routing, actions, and simulation steps expose typed values
and events that a game can translate into its own interface.

Start with a complete ``SimulationState``, construct a ``SimulationSession``,
and advance it one step at a time. The session applies commands, motive decay,
buffs, autonomous decisions, movement, and action execution in a stable order.

```swift
var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates
)

let step = try session.step(
    bySeconds: 1,
    commands: [.cancelInteraction(simID: simID)]
)
```

Use the separate wants-and-fears product when aspiration is needed; core
simulations do not require it.

## Topics

### Tutorials

- <doc:Tutorials>
- <doc:Getting-Started>
- <doc:Running-A-Simulation>
- <doc:Creating-Content>
- <doc:Code-Examples>

### World and Session

- ``SimulationState``
- ``SimulationSession``
- ``SimulationStepResult``
- ``SimulationEvent``
- ``SimulationCommand``

### Motives and Autonomy

- ``MotiveLevels``
- ``MotiveSystem``
- ``MotiveDecayRates``
- ``AutonomyScoringSystem``
- ``MotiveBenefit``
- ``MotiveSignal``

### Items and Actions

- ``ItemIdentity``
- ``ItemDefinition``
- ``PlacedItem``
- ``InteractionDefinition``
- ``InteractionActionState``
- ``InteractionRoutingSystem``

### Buffs and Content

- ``BuffRuleSet``
- ``TimedBuff``
- ``ContentComposition``
- ``ContentPack``
- ``ItemDefinitionCatalog``

### Robusta Scripts

- ``InteractionScript``
- ``InteractionScriptSystem``
- ``InteractionScriptError``
- ``InteractionScriptInput``
- ``InteractionScriptResult``
