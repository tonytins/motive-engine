# ``MotiveEngineSWAF``

Give Sims wants, fears, memories, and a lifelong goal.

## Overview

Motive Engine decides what a Sim needs right now. This optional library, wants and
fears or SWAF for short, adds what a Sim hopes for: get promoted, make a friend,
don't go hungry.

It runs beside a `SimulationSession` and never changes it. You keep one
``AspirationState`` per Sim, tell ``AspirationSystem`` what happened, and get back
a new state with a list of events.

@Snippet(path: "aspirationBoard", slice: "observe")

Start with <doc:Connecting-To-A-Session>. If you'd rather learn step by step, the
tutorial begins at <doc:SWAF-Tutorials>.

## Topics

### Essentials

- <doc:Connecting-To-A-Session>
- <doc:SWAF-Tutorials>
- ``AspirationSystem``
- ``AspirationState``

### Running a Board

- <doc:Shaping-The-Board>
- ``AspirationProfile``
- ``WantFearSlot``
- ``AspirationUpdate``
- ``AspirationEvent``
- ``AspirationError``

### Wants and Fears

- ``WantFearCatalog``
- ``WantFearDefinition``
- ``WantFearID``
- ``WantFearKind``
- ``WantFearTrigger``
- ``GameEventID``
- ``SWAFTag``
- ``WantFearCatalogError``
- ``WantFearDefinitionError``

### Targets

- ``WantFearTarget``
- ``WantFearTargetError``

### Memories

- <doc:Memories-And-Lifetime-Wants>
- ``SWAFMemory``
- ``MemoryID``
- ``SWAFMemoryError``

### Lifetime Wants

- ``LifetimeWantSystem``
- ``LifetimeWantDefinition``
- ``LifetimeWantID``
- ``LifetimeWantState``
- ``LifetimeWantProgress``
- ``LifetimeWantUpdate``
- ``LifetimeWantEvent``
- ``LifetimeWantDefinitionError``
- ``LifetimeWantCatalogError``
- ``LifetimeWantError``
