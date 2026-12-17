# Passive Effects with Buffs

Change motives without an interaction, from a nearby stereo to a lasting good mood.

## Overview

Buffs affect Sims who didn't choose anything. There are two kinds. A rule looks
at each Sim on every step and decides whether it applies. A timed buff is given to
one Sim and wears off.

Both are optional, and a session with neither behaves as if buffs didn't exist.

### Ambient items

``AmbientBuffRule`` is built in. It applies an item's ``ItemDefinition/signals``
to every Sim within a number of tiles, counted horizontally and vertically. Only
items with the ``ItemModifier/ambient`` modifier take part.

@Snippet(path: "passiveEffects", slice: "ambient")

Signals do nothing until you add this rule, which is the usual reason a stereo
seems to have no effect.

### Your own rules

Conform to ``BuffRule`` and return the signals that apply, or an empty array:

@Snippet(path: "passiveEffects", slice: "rule")

A rule must return the same answer for the same ``BuffContext``. Don't read a
clock or a random number, and don't count steps. Anything that has to be
remembered belongs in a timed buff or in your game.

Pass the rules to the session:

@Snippet(path: "passiveEffects", slice: "session")

### Timed buffs

Create a ``TimedBuff`` and send it as a command:

@Snippet(path: "passiveEffects", slice: "timed")

A Sim has at most one timed buff per ID. Applying the same ID again restarts the
buff instead of stacking it. Use different IDs for effects that should add up.

### What the events tell you

@Snippet(path: "passiveEffects", slice: "events")

Buffs apply after decay and before free will, so a Sim decides with the buffed
motives. All signals are added up before motives are limited to 0 through 100,
which means the order of your rules never matters.

> Important: A rule that throws, or returns a signal that isn't a finite number,
> fails the whole step. Rules are your game's code, so they don't get the
> second chances that scripts do.
