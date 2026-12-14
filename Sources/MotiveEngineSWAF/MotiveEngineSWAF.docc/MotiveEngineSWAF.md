# ``MotiveEngineSWAF``

Add short-term wants, lifetime wants, memories, aspiration, promises, and timed fulfillment to a Motive Engine session.

## Overview

Motive Engine SWAF is an optional extension. It reads motive state and typed
simulation events, then returns new aspiration state and session commands.
Its operations do not mutate a session or a caller's aspiration state.

Start with an ``AspirationProfile``, an ``AspirationState``, and a
``WantFearCatalog``. Roll entries from the catalog, record notable game
events as ``SWAFMemory`` values, observe completed actions or reported game
events, and apply any returned commands in the next step.

## Topics

### Tutorials

- <doc:Tutorials>
- <doc:Wants-And-Fears>
- <doc:Code-Examples>

### Aspirations

- ``AspirationProfile``
- ``AspirationState``
- ``AspirationSystem``
- ``AspirationUpdate``
- ``AspirationEvent``

### Want and Fear Catalog

- ``WantFearCatalog``
- ``WantFearDefinition``
- ``WantFearSlot``
- ``WantFearKind``
- ``WantFearTrigger``
- ``WantFearTarget``
- ``WantFearTargetError``

### Memory History

- ``SWAFMemory``
- ``MemoryID``
- ``SWAFMemoryError``

### Lifetime Wants

- ``LifetimeWantID``
- ``LifetimeWantDefinition``
- ``LifetimeWantState``
- ``LifetimeWantProgress``
- ``LifetimeWantSystem``
- ``LifetimeWantEvent``
- ``LifetimeWantUpdate``
- ``LifetimeWantDefinitionError``
- ``LifetimeWantCatalogError``
- ``LifetimeWantError``
