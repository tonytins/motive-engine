# Social Interactions

Let Sims interact with each other, and keep track of how they feel about it.

## Overview

A social interaction works like an item interaction, with a Sim in place of the
item. One Sim acts, walks over, and stays the owner of the action. The other is
the target and stays put until the action ends.

### Define an interaction

Use an ``ItemDefinition`` with the ``ItemModifier/sim`` modifier, and pass it to
the session. Its ID must not match any item in your catalog.

@Snippet(path: "socialInteractions", slice: "definition")

Content packs can't provide these yet, so your game supplies them in code. From
here on free will can pick them, and a player can request one:

@Snippet(path: "socialInteractions", slice: "start")

Both Sims must be free and on the same lot. Neither can start anything else until
the action ends.

### Relationships

A ``SimRelationship`` is how one Sim feels about another, from 0 to 100. It has a
direction: Bob may adore Betty while Betty barely tolerates Bob. A pair with no
value counts as a neutral 50 in social interactions.

The value changes ``MotiveType/social`` in two ways:

- Free will multiplies an advertised social benefit by the actor's relationship
  divided by 100, so Sims seek out people they like.
- While the action runs, each Sim's social effect is multiplied by its own feeling
  toward the other. The same chat can be lovely for one and dull for the other.

Other motives aren't scaled.

### Decide what friendship means

The engine stores relationships and never changes them on its own. Raise or lower
them with ``SimulationCommand/setRelationship(_:)``:

@Snippet(path: "socialInteractions", slice: "friendship")

That example changes only the actor's feelings. Send a second command for the
other direction if both should grow closer.

Each change comes back as a
``SimulationEvent/relationshipChanged(from:to:previous:current:)`` event. Compare
the two values against your own thresholds to decide when someone has made a
friend. `previous` is `nil` the first time a pair gets a value.
