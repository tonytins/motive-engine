# Scripting Interactions

Let an interaction's effects depend on the Sim who starts it.

## Overview

Robusta is a small language for item behavior. A script runs once, when a Sim
starts an interaction. It reads the Sim, reports some effects, and those effects
last until the action ends.

Mods name their scripts in `items.xml`, and loading a pack compiles them for you.
You can also compile one in code:

@Snippet(path: "robustaScripts", slice: "compile")

Attach it to an interaction. Its effects replace the written
``InteractionDefinition/motiveEffects``, which remain as a fallback if the script
is ever turned off.

@Snippet(path: "robustaScripts", slice: "attach")

Scripts don't affect free will, which sees only what the interaction advertises.

### What a script can read

| Name | Value |
| --- | --- |
| `sim.id`, `sim.posture` | Text. Posture is `"standing"` or `"sitting"`. |
| `sim.hunger`, `sim.energy`, `sim.hygiene`, `sim.bladder`, `sim.social`, `sim.fun` | Numbers from 0 to 100. |
| `item.id`, `item.definition` | Text: the placed item and its definition. |
| `interaction.id`, `interaction.name` | Text. |
| `interaction.duration` | A number of seconds. |
| `target.id`, `target.posture`, and `target.` followed by a motive | The same values for the other Sim, in social interactions only. |

### What a script can do

A script can call `effect.fulfill(motive, strengthPerSecond)`, once per effect.
That is its only way to reach the simulation. It can't move a Sim, read a file, or
see the clock.

`print` is useful while you write a script. A session ignores its output, but you
can read it by running the script yourself:

@Snippet(path: "robustaScripts", slice: "evaluate")

### When a script is wrong

Mistakes surface at two points:

- **When it compiles.** ``InteractionScript/init(source:using:)`` throws a
  ``LexError``, ``ParseError``, or ``ProgramError`` for bad syntax or structure. It
  also checks calls to `effect.fulfill` whose arguments are written out, and throws
  an ``InteractionScriptError`` for a misspelled motive.
- **When it runs.** The action fails with an ``InteractionScriptFailure``, and the
  step continues. <doc:Loading-Content-Packs#Broken-scripts> explains what happens
  if it keeps failing.

A run is limited to 100,000 instructions and 256 nested calls. An endless loop
becomes a ``RuntimeError`` instead of a frozen game.

### A quick look at the language

```text
mod appetite
    func portion(hunger)
        if hunger < 30
            return 4
        end
        return 2
    end
end

state default
    func stateEntry()
        val amount = appetite.portion(sim.hunger)
        effect.fulfill("hunger", amount)
    end
end
```

Every program needs a `default` state with a `stateEntry` function. `val` declares
a fixed value and `mut val` one that can change. Blocks close with `end`.

The language also has loops, `match`, `try` and `catch`, and a three-valued truth
type. The
[Robusta reference](https://github.com/tonytins/motive-engine/blob/main/Sources/MotiveEngine/VM/README.md)
covers all of it.

### Run Robusta on its own

Robusta doesn't depend on the simulation. ``RobustaVM`` runs any program and
returns what it printed:

@Snippet(path: "robustaScripts", slice: "run")
