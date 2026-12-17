# Shaping the Board

Control which wants and fears appear, how long they stay, and what they're worth.

## Overview

``AspirationProfile`` holds the settings for one Sim, and ``WantFearDefinition``
holds the content. Between them you can make anything from a fixed to-do list to a
stream of passing wishes.

### What gets rolled

Each open slot is filled by a weighted draw. An entry's weight is:

- its ``WantFearDefinition/baseWeight``,
- plus the weight of every tag the Sim has,
- plus each motive weight times that motive's urgency, `(100 - level) / 100`.

A want with an energy weight of 4 therefore comes up far more often for a tired
Sim. An entry never appears if the Sim lacks one of its required tags, if its
weight isn't above zero, or if it's already on the board. Slots stay empty when
nothing qualifies.

A ``SWAFTag`` is any label your game likes, such as `stage:adult` or
`hobby:cooking`. The engine compares tags and never interprets them.

The same seed, catalog, and calls always give the same board.

### Triggers

| Trigger | Checked by |
| --- | --- |
| ``WantFearTrigger/interactionCompleted(itemDefinitionID:interactionDefinitionID:)`` | ``AspirationSystem/observe(_:events:catalog:motives:)`` |
| ``WantFearTrigger/motiveBelow(_:level:)`` | ``AspirationSystem/observe(_:events:catalog:motives:)`` |
| ``WantFearTrigger/gameEvent(_:)`` | ``AspirationSystem/report(_:to:target:catalog:motives:)`` |

When an entry is fulfilled, its slot is rolled again at once, though never into the
same entry.

### Targets

"Befriend someone" and "befriend Betty" can share a definition. Use
``AspirationSystem/setTarget(_:for:in:catalog:)`` to tie a board entry to one Sim
or item. Without a target it matches anyone.

A game event can target a Sim or an item, and a completed interaction can target an
item. Motive triggers can't have a target. If a target leaves the world, cancel the
entry or give it a new target. The library doesn't know the target is gone.

### Scoring

Each entry has one ``WantFearDefinition/rewardPoints`` value. A want adds it to
both the ``AspirationState/aspiration`` bar and the
``AspirationState/rewardPoints`` balance, and a fear subtracts it from both.

The bar stops at 0 and 100, so large values fill it in one go. The balance stops at
zero unless the profile allows it to go negative. Call
``AspirationSystem/decay(_:ratePerSecond:overSeconds:)`` if the bar should fall over
time.

### Locks

A locked entry survives rerolls. ``AspirationProfile/lockLimit`` limits how many a
Sim can hold, and wants and fears share the limit.

### Wishes instead of fears

With different settings, the board becomes a set of offers the player can promise
to fulfill:

@Snippet(path: "aspirationBoard", slice: "wishes")

With ``AspirationProfile/requiresPromise``, locking an entry is the promise, and
only promised entries count. ``AspirationProfile/offerLifetimeSeconds`` removes
offers that go unpromised for too long. For that, call
``AspirationSystem/advance(_:bySeconds:)`` on every step. Expired slots stay empty
until you reroll.
