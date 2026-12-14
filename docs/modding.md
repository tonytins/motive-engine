# Modding Guide

Motive Engine loads all content through content packs. The base game, its
expansions, and your mods use the same format, so anything the base game can
define, a mod can define too.

This guide covers what you can build today: items, their interactions, and
Robusta scripts that decide what an interaction does. Features that are
planned but not finished are listed at the end.

Working packs to copy from are in
[`Examples/NewbieHouse/Content`](../Examples/NewbieHouse/Content): a base
pack, a mod that depends on it and overrides its TV, and a deliberately
broken mod. Run `swift run NewbieHouse path/to/your-pack` to try your own
pack against them.

## Your first pack

A pack is a folder. Only the manifest is required.

```text
kitchen-plus/
  pack.xml           the manifest
  items.xml          item definitions (optional)
  scripts/
    feast.rob        Robusta scripts used by interactions
```

While you work on a mod, keep it unpacked. The engine reads the folder
directly, so you can edit a file and reload without repackaging. A packed
format for distribution is planned.

## The manifest: `pack.xml`

```xml
<pack xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
      xsi:noNamespaceSchemaLocation="https://raw.githubusercontent.com/tonytins/motive-engine/main/schema/pack.xsd"
      id="kitchen-plus" name="Kitchen Plus" version="1">
  <dependencies><pack id="base"/></dependencies>
  <overrides><item id="base:fridge"/></overrides>
</pack>
```

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | Yes | Your pack's identifier. It prefixes every item you define, so it can't contain `:` or spaces. Pick something unlikely to clash with other mods. |
| `name` | Yes | The name players see. |
| `version` | Yes | The version of the pack format you wrote, as a whole number. This engine reads version `1`; it refuses packs written for a version it doesn't know. It isn't your mod's own version; track that in your change notes or wherever you publish the mod. |
| `dependencies` | No | Packs that must load before yours. List every pack whose items you use or replace. |
| `overrides` | No | Items from other packs that you replace. See [Replacing another pack's items](#replacing-another-packs-items). |

The full schema is [`schema/pack.xsd`](../schema/pack.xsd).

The `xsi:noNamespaceSchemaLocation` attribute lets XML editors validate the
file as you edit it. Use [`schema/pack-items.xsd`](../schema/pack-items.xsd)
for `items.xml`.

## Items: `items.xml`

```xml
<items xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
       xsi:noNamespaceSchemaLocation="https://raw.githubusercontent.com/tonytins/motive-engine/main/schema/pack-items.xsd">
  <item id="radio" name="Kitchen Radio">
    <modifiers>
      <modifier>ambient</modifier>
      <modifier>recreation</modifier>
    </modifiers>
    <signals><motive name="fun" rate="0.25"/></signals>
    <interactions>
      <interaction id="listen" name="Listen" duration="30">
        <advertises><motive name="fun" rate="1.5"/></advertises>
        <effects><motive name="fun" rate="1.5"/></effects>
      </interaction>
    </interactions>
  </item>
</items>
```

### Item fields

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | Yes | The item's ID within your pack. `radio` in pack `kitchen-plus` becomes `kitchen-plus:radio`. |
| `name` | Yes | The name players see. |
| `modifiers` | Yes | What kind of item it is. Use an empty list for none. See below. |
| `blocking` | No | Whether Sims can walk through it. Leave it out to use the modifiers' default. |
| `capacity` | No | How many Sims can use it at once. Defaults to `1`. |
| `signals` | No | Passive effects on nearby Sims, per second, for `ambient` items. These apply only when the game turns on ambient buffs. |
| `interactions` | No | What Sims can do with the item. |

The modifiers are `appliance`, `bed`, `shower`, `toilet`, `recreation`,
`chair`, `skill`, `ambient`, and `sim`. Items block movement by default if
any modifier except `ambient` or `sim` is present.

Sim-targeted interaction definitions are supplied to `SimulationSession` by
the game using the `sim` modifier. Item packs do not currently author
Sim-targeted interactions.

### Interaction fields

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | Yes | Unique within the item. |
| `name` | Yes | The action name players see, such as "Have a Snack". |
| `duration` | Yes | How long the interaction lasts, in simulated seconds. Must be more than zero. |
| `advertises` | No | What the interaction promises. Free will uses this to decide what a Sim wants to do. |
| `effects` | No | What actually happens to the Sim's motives while it runs. Ignored when `script` is set. |
| `posture` | No | `standing` or `sitting`, if the Sim must be in that posture to start. |
| `script` | No | A script in your `scripts` folder, without the `.rob` extension. |

### Motives

Motive values are rates per second. The motives are `hunger`, `energy`,
`hygiene`, `bladder`, `social`, and `fun`. Each motive ranges from 0 to 100,
where lower means the Sim needs it more. Positive rates fill a motive and
negative rates drain it.

`advertises` and `effects` are separate on purpose. An item can advertise
more than it delivers, like a fancy fridge whose food is disappointing, and
free will still falls for it.

Motive maps such as `signals`, `advertises`, and `effects` contain one
`<motive>` element per motive, with its per-second rate in `rate`.

## Scripts

A script decides an interaction's effects when a Sim starts it. Scripts are
written in Robusta and live in your pack's `scripts` folder.

```robusta
// scripts/feast.rob
state default
    func stateEntry()
        if sim.hunger < 30
            effect.fulfill("hunger", 4)
            effect.fulfill("fun", 0.5)
        else
            effect.fulfill("hunger", 2)
        end
    end
end
```

Every script needs a `default` state with a `stateEntry()` function. The
engine runs it once, when a Sim starts the interaction. The effects it
reports stay the same until the interaction ends.

### What a script can read

| Value | Type |
| --- | --- |
| `sim.id` | text |
| `sim.posture` | `"standing"` or `"sitting"` |
| `sim.hunger`, `sim.energy`, `sim.hygiene`, `sim.bladder`, `sim.social`, `sim.fun` | number, 0 to 100 |
| `item.id` | the placed item's ID |
| `item.definition` | the item's full ID, such as `kitchen-plus:radio` |
| `interaction.id`, `interaction.name` | text |
| `interaction.duration` | number, in seconds |

These values are read-only.

### What a script can do

Call `effect.fulfill(motive, ratePerSecond)` once for each effect. A script
with no `effect.fulfill` calls makes the interaction do nothing. When an
interaction has a script, the script's effects replace that interaction's
`effects` entirely.

Scripts can't change anything else in the game directly, and `print` output
is not shown during play.

For the full language, see the
[Robusta reference](../Sources/MotiveEngine/VM/README.md).

### Limits

A script stops with an error if it runs more than 100,000 instructions or
nests function calls more than 256 deep. Keep scripts short; they run every
time a Sim starts the interaction.

## Replacing another pack's items

To replace an item, write its full ID, including the other pack's prefix,
and list it in your manifest. In `pack.xml`:

```xml
<pack id="kitchen-plus" name="Kitchen Plus" version="1">
  <dependencies><pack id="base"/></dependencies>
  <overrides><item id="base:fridge"/></overrides>
</pack>
```

In `items.xml`:

```xml
<items>
  <item id="base:fridge" name="Deluxe Fridge">
    <modifiers><modifier>appliance</modifier></modifiers>
  </item>
</items>
```

The rules:

- You must list the item in `overrides`. An item with another pack's prefix
  that isn't listed is an error, so you can't replace something by accident.
- The other pack must be one of your dependencies, directly or through
  another dependency.
- Every item you list in `overrides` must exist in that pack, and you must
  define it in your `items.xml`.
- Your replacement takes over the whole item, including its interactions.
  Copy anything you want to keep.

When two mods replace the same item, the one that loads later wins. The game
can show players which mods conflict.

## Lot layouts

A lot layout is XML separate from a content pack. It places items by
qualified definition ID and gives each starting Sim a level for all six
motives:

```xml
<lot xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
     xsi:noNamespaceSchemaLocation="https://raw.githubusercontent.com/tonytins/motive-engine/main/schema/lot.xsd"
     version="2" width="8" height="6" household="newbie">
  <items>
    <item id="fridge" definition="base:fridge" x="0" y="0"/>
    <item id="radio" definition="kitchen-plus:radio" x="3" y="1"/>
  </items>
  <sims>
    <sim id="bob" name="Bob" x="0" y="3">
      <motives>
        <motive name="hunger" level="25"/>
        <motive name="energy" level="70"/>
        <motive name="hygiene" level="80"/>
        <motive name="bladder" level="60"/>
        <motive name="social" level="55"/>
        <motive name="fun" level="40"/>
      </motives>
    </sim>
    <sim id="betty" name="Betty" x="1" y="3">
      <motives>
        <motive name="hunger" level="70"/>
        <motive name="energy" level="55"/>
        <motive name="hygiene" level="65"/>
        <motive name="bladder" level="75"/>
        <motive name="social" level="45"/>
        <motive name="fun" level="60"/>
      </motives>
    </sim>
  </sims>
  <relationships>
    <relationship from="bob" to="betty" value="65"/>
    <relationship from="betty" to="bob" value="55"/>
  </relationships>
</lot>
```

An optional `household` assigns every Sim in the layout to that household.
Layouts without a `version` attribute are version 1. Version 2 adds the
optional `relationships` section, which stores directed pairs with values from
0 to 100. `from` is the Sim whose score this is; `to` is the other Sim.
Direction matters, and an omitted pair is treated as neutral (50) for social
interactions. Every endpoint must name a Sim in the layout, and each directed
pair may appear once. Older readers reject version 2 rather than silently
ignoring relationships. The older per-Sim `relationship` attribute is retained
for compatibility but remains ignored; it has no target and is not converted
into a pair.
If a layout places an item from a pack that isn't loaded, the game decides
whether that's an error or the item is left off and reported. The full schema
is [`schema/lot.xsd`](../schema/lot.xsd); NewbieHouse has a complete
[`lot.xml`](../Examples/NewbieHouse/lot.xml) example.

## Wants and fears

The optional `MotiveEngineSWAF` product reads a standalone `swaf.xml`
catalog. These catalogs are not loaded from content packs yet. Each short-term
entry has exactly one trigger: a game event, a completed interaction, or a
motive below a level. The catalog can also contain lifetime wants.

```xml
<swaf xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
      xsi:noNamespaceSchemaLocation="https://raw.githubusercontent.com/tonytins/motive-engine/main/schema/swaf.xsd">
  <entry id="get-promoted" kind="want" name="Get promoted" reward-points="1500">
    <required-tags><tag value="stage:adult"/></required-tags>
    <trigger><event id="promoted"/></trigger>
  </entry>
  <entry id="sleep-in-bed" kind="want" name="Sleep in a bed" reward-points="100">
    <motive-weights><motive name="energy" weight="4"/></motive-weights>
    <trigger><interaction-completed item-definition="bed"/></trigger>
  </entry>
  <entry id="go-hungry" kind="fear" name="Go hungry" reward-points="50">
    <trigger><motive-below name="hunger" level="10"/></trigger>
  </entry>
  <lifetime-wants>
    <lifetime-want id="raise-children" name="Raise three children"
                    event="child-raised" required-memories="3">
      <recommendation-tags><tag value="aspiration:family"/></recommendation-tags>
    </lifetime-want>
  </lifetime-wants>
</swaf>
```

`weight` defaults to `1`; tag and motive weights are optional. An interaction
trigger needs at least one of `item-definition` or `interaction`. Games pass
the XML data to `WantFearCatalog(xmlData:)`. The full schema is
[`schema/swaf.xsd`](../schema/swaf.xsd). Complete examples are
[`schema/examples/swaf.xml`](../schema/examples/swaf.xml) and the
friendship-focused
[`Examples/NewbieHouse/swaf.xml`](../Examples/NewbieHouse/swaf.xml).

Each want or fear has one nonnegative `reward-points` value. Fulfilling a want
adds it to the tracked aspiration meter and reward balance; realizing a fear
subtracts it. The meter remains between 0 and 100. A profile may allow fear
losses to take the reward balance below zero. A want related to the selected
lifetime goal's event and target earns 50% extra reward points; fears and the
aspiration meter do not receive this bonus. The current version-1 SWAF format
does not accept the removed `aspiration` attribute.

Each lifetime want counts a required number of memories with one game-defined
event ID. The game selects the active definition and can optionally target a
specific Sim or item; a targeted goal counts only memories that refer to that
entity. Progress is derived from the full memory history, including memories
recorded before selection, and a completed goal stays selected until the game
explicitly selects a replacement. Tags only recommend goals: every definition
in `WantFearCatalog.lifetimeWants` remains selectable. Use
`LifetimeWantSystem.recordMemory` to receive an ordered completion event when
a new memory completes the goal. The game controls whether and when to replace
a completed goal.

Targets are runtime board state, not catalog content. A game can assign a
`WantFearTarget.sim` or `WantFearTarget.item` with
`AspirationSystem.setTarget`. Game-event triggers support either target;
completed-interaction triggers support a specific placed item; motive
threshold triggers cannot be targeted. Entries without a target remain
wildcards. If a target is removed from the world, the game must explicitly
cancel or retarget that board entry.

## Load order

The game or player decides the order packs load in. The engine changes it
only to make sure each pack loads after its dependencies. A missing
dependency, or two packs that depend on each other, stops the packs from
loading.

## When something is wrong

The engine checks your pack when it loads, before any Sim touches your
items. These problems are reported with the file they came from:

- a missing or malformed `pack.xml` or `items.xml`;
- an unknown motive name or modifier;
- a script that is missing, isn't UTF-8 text, or doesn't compile;
- an `effect.fulfill` call with a written-out motive name that doesn't
  exist, a non-number strength, or the wrong number of arguments.

Some problems only show up while the game runs, such as a script that throws
an error or computes an invalid effect. When that happens, only that one
interaction fails for that Sim, and the game is told why. If free will chose
the interaction, the Sim picks the next best thing instead, so a broken
script can't stop the simulation.

If a script keeps failing, the engine escalates step by step:

1. After a failure, free will leaves the interaction alone for a while, then
   tries again. One success resets the count.
2. After several failures in a row, your script is switched off. If the
   interaction has `effects`, it keeps working with those, so writing
   sensible `effects` alongside a script is a good safety net.
3. If it has no `effects`, the interaction is switched off.
4. If several interactions in your pack break this way, the whole pack is
   switched off, along with any packs that depend on it. Your items stay
   where players placed them but can't be used.

Switched-off content stays off, even after the game is saved and reloaded,
until the player turns it back on. Fix the problem and ask players to
re-enable your mod.

Packs can only read files inside their own folder. Paths that leave the
folder, including through symbolic links, are rejected.

## For game developers

Load each pack, then combine them in your chosen order:

```swift
let packs = try packFolders.map { folder in
    try ContentPack(loadingFrom: DirectoryContentSource(directory: folder))
}
let composition = try ContentComposer.compose(packs)

// Tell players which mods replace the same item. The last one listed wins.
for conflict in composition.conflicts {
    print("\(conflict.packIDs.map(\.rawValue)) all replace \(conflict.definitionID.rawValue)")
}

var session = try SimulationSession(
    state: worldState,
    itemCatalog: composition.catalog,
    motiveDecayRates: decayRates
)
```

Loading errors are `ContentPackError` values. `invalidFile` includes the
path of the file at fault, which is usually what a mod author needs to see.
To read packs from somewhere other than a folder, such as your own archive
format, conform a type to `ContentSource`. Extensions can read their own
files from a loaded pack through `pack.source`.

## Not available yet

These are planned in the [roadmap](./ROADMAP.md):

- a packed format for distributing mods;
- wants and fears loaded as part of content packs;
- source line numbers in script runtime errors.
