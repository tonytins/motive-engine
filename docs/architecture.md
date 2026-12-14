# Architecture Overview

Motive Engine is intended to provide reusable simulation AI for needs-driven
life simulation games. It defines its own rules and should remain independent
of a game's renderer, UI, and presentation.

## Current foundations

The current codebase has a deterministic simulation loop for its supported
workflows, with the remaining gaps tracked in the roadmap:

- motive values and signals, including complete per-Sim motive snapshots
  with clamped 0–100 values and pure `MotiveSystem.decay` and
  `MotiveSystem.fulfill` transformations;
- complete, finite, nonnegative per-second decay-rate tables;
- item identities, modifiers, and legacy JSON motive-signal decoding;
- an optional buff contract with an ambient buff rule;
- an optional wants and fears (SWAF) extension with tag- and motive-weighted
  rolls, targeted memories, lifetime wants, and a shared reward-point score;
- grid geometry and pathfinding;
- a `SimulationSession` that applies commands, autonomy, movement, buffs,
  scripts, actions, and typed events;
- validated, directed relationship values between Sims;
- a partial household sleep-event roster;
- the independent Robusta scripting implementation.

Motive state requires a value for every `MotiveType`; missing values or
decay rates are rejected during construction. Finite motive levels are
clamped to 0–100. Decay rates must be finite and nonnegative. Elapsed
time must be finite and nonnegative. Fulfillment signals may be negative
to support draining effects, but must be finite. Equal lowest motive
values are resolved in `MotiveType` declaration order for repeatable
results.

The transformations are exposed as a system over immutable value
snapshots:

```swift
let levels = try MotiveLevels(
    levels: Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 50.0) })
)
let decayRates = try MotiveDecayRates(
    ratesPerSecond: Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.01) })
)
let nextLevels = try MotiveSystem.decay(levels, using: decayRates, overSeconds: 1)
```

## Data-oriented direction

The simulation should center on explicit data and systems that transform
it, rather than placing the simulation rules inside objects representing
individual Sims or items. This does not require a full ECS. Begin with
ordinary typed Swift values and collections; specialize storage only if
measured scale requires it.

Keep these concepts distinct:

- **Definitions** are reusable content, such as item definitions,
  interaction offers, motive profiles, buff rules, and aspiration
  catalogs.
- **Instance state** is the changing state of a particular Sim, item,
  household, or lot.
- **Commands and events** represent requested actions and facts observed
  during simulation.
- **Systems** read explicit inputs and produce state changes or results.
- **Snapshots and reports** expose read-only views to decision policies,
  extensions, debugging tools, and the game.

Every stable identifier, such as `SimID`, `ItemDefinitionID`, or `BuffID`,
conforms to `StringIdentifier`: it rejects empty strings when created or
decoded and encodes as a single JSON string. `ItemDefinitionID` and
`ItemInstanceID` are distinct, content-supplied string identifiers. A definition catalog stores reusable content by
definition ID, while `PlacedItem` stores an instance ID, a definition
reference, and a position. Multiple placed instances can therefore
share one item definition without duplicating its content. Empty IDs and
duplicate definition IDs are rejected. The catalog does not yet manage
lot placement or instance uniqueness. `LotState` validates placement
bounds and local uniqueness, while `SimulationState` validates that item
instance IDs are unique across lots.

`SimStateData`, `HouseholdState`, and `LotState` hold world state keyed by
the stable `SimID`, `HouseholdID`, and `LotID` values. `SimulationState`
indexes these values and validates household membership, current-lot
references, per-lot Sim positions, and global item-instance uniqueness when
it is created. A Sim on a lot must have an in-bounds grid position, and two
Sims cannot occupy the same tile.
Households and lots are independent: household members can be on different
lots, and a Sim can have no current lot or position. A Sim state holds motive
values, posture, and an optional active interaction action. `SimulationState`
also holds directed `SimRelationship` values in the range 0–100; pairs must
refer to Sims in the state and may appear only once. The game updates these
values with a session command. Missing pairs use a neutral value of 50 for
social interactions, and the engine does not advance relationships itself.
`GridSize` exposes lot bounds through `LotState`, which requires positive
dimensions.

`ItemDefinition.interactionCapacity` defaults to one and must be positive.
The session counts an active interaction as a capacity reservation, including
while its Sim is routing to the item.

`InteractionRoutingSystem` finds a deterministic shortest path to a free
orthogonal neighbor of an interaction item. Blocking item tiles and tiles
occupied by other Sims are excluded from both paths and approach positions.
Movement remains separate from autonomy scoring.

`SimulationSnapshot` exposes the state as read-only entity arrays ordered by
stable ID for deterministic client iteration, including directed relationships.
`SimulationStepResult` pairs a resulting snapshot with ordered
`SimulationEvent` values for motive changes, buff effects, timed buffs starting
and expiring, action and relationship changes, current-lot changes, and
position changes.

`SimulationPhasePlan.standardOrder` records the order:
commands, motive decay, buffs, offer generation, eligibility, autonomous
decision, movement, action execution, then events. Commands and action
execution own authoritative writes; motive decay and buffs update motive
state;
offer generation, eligibility, and decision produce derived values;
movement updates position after action selection; events observe the final
step state.

`SimulationSession` coordinates one validated world state across simulation
steps. It applies player interaction, cancellation, and relationship-update
commands, decays motives, applies optional buffs, chooses reachable eligible
interactions for idle Sims, moves actors one grid tile per step, and advances
an action only after its actor reaches an available adjacent tile. Sims and
events are processed in stable-ID and phase order. A cancellation suppresses
autonomous reselection for that Sim during the same step. Scripted interactions
run when their action starts. If an offer has a script, the session evaluates
it with the actor's current state and, for Sim interactions, the target's
current state. The action applies the script's effects instead of the written
`motiveEffects` for its whole duration. The effects are stored in the action's
`motiveEffects`. A script that throws, exceeds the instruction
limit, or reports an invalid effect does not stop the step: the action ends
as `.failed(.scriptFailed(failure))`, where the typed
`InteractionScriptFailure` separates runtime errors from invalid effects, and
an `actionChanged` event reports it. Invalid `effect.fulfill` calls with
literal arguments are rejected earlier, when the script is created.
A failed player command then keeps autonomy idle for that Sim for the rest of
the step, while autonomy reports the failure and tries the next useful offer.
Scripts do not change ranking. An action waits if other Sims temporarily
occupy every approach tile and fails only when the static lot layout has no
route. A rejected command leaves the session unchanged. The session does not
transfer Sims between lots or own concurrency; callers can isolate it at their
concurrency boundary.

An `ItemDefinition` can also contain reusable `InteractionDefinition`
values. Each interaction has its own stable ID, a name, advertised
`MotiveBenefit` values, separate `MotiveSignal` effects, and
`InteractionRequirements`. Requirements currently support a required
actor posture.
`ItemDefinitionCatalog.interactionOffers(for:)` combines those
definitions with a `PlacedItem` to produce instance-specific
`InteractionOffer` values. Offers contain advertised benefits and the
separate execution effects and duration from their definition. They are
candidates for eligibility checks, not proof that an interaction is
reachable or currently usable. The catalog resolves an unknown item
definition as an error, and rejects duplicate interaction IDs within
one item definition. Durations must be positive and finite. Advertised
benefits and actual effects must have finite strengths, but they are
deliberately allowed to differ.

Games supply Sim-targeted interaction definitions separately from content
packs. Definitions use the existing `sim` modifier, and
`ItemDefinitionCatalog.simInteractionOffers(targeting:)` creates one offer for
a concrete target Sim. The offer retains that target identity through
eligibility, autonomy, routing, scripts, and action execution. The target must
be a different Sim on the same lot. One action is stored on the actor and
reserves both participants while it runs; only the actor moves, to a free tile
next to the stationary target. Completion, interruption, or failure releases
the target.

`InteractionEligibilitySystem.evaluate` checks an offer against optional
actor, item, and target-Sim snapshots. Actor snapshots provide posture and
whether the actor can start another interaction. Item snapshots provide
current availability, capacity, and occupancy; target snapshots provide
whether the target can participate. Missing snapshots, unavailable
actors/items/targets, posture mismatches, and full capacity are returned as
explicit reasons in a stable order. Snapshot construction rejects
negative capacity or occupancy; zero capacity and over-capacity
occupancy are represented and report as full. Eligibility does not
check location, routing, motives, or autonomy policy.

`AutonomyScoringSystem.rank` accepts offers the caller has already found
eligible and scores them against a complete `MotiveLevels` snapshot.
For each motive, urgency is `(100 - level) / 100`. Advertised benefit rates
are summed per motive and multiplied by that motive's urgency; negative
benefits lower the score. The explainable result includes each motive's
level, urgency, combined advertised rate, and weighted contribution.
For Sim interactions, the session scales the advertised social benefit by the
actor's directed relationship toward the target before ranking.

Ranked candidates sort by descending score, then item-instance ID,
item-definition ID, and interaction ID. An offer is useful only when its
total score is greater than zero, so the ranking has no selected offer
when all scores are zero or negative. Non-finite scores are reported as
errors. Scoring neither
changes motive state nor applies the separate execution effects. Eligibility
must be evaluated by the caller first; player-command priority and free-will
policy are not part of this scoring system.

`InteractionActionSystem.start` creates an action state from an offer
selected by either `.playerCommand` or `.autonomy`. The caller checks
eligibility before starting. `advance` applies motive effects only over
the active time in that step, bounded by the configured duration. When
the duration is reached, the action completes; excess requested time is
ignored. Interruption and failure stop a running action without undoing
effects already applied. Failure reasons are explicit values supplied by
the caller. Terminal actions cannot be advanced or terminated again.
These transitions return new values and do not own or mutate authoritative
simulation state.

For a Sim interaction, the session applies the action's social effect to both
participants. Each participant's effect is multiplied by their own directed
relationship toward the other Sim divided by 100. Other motive effects are
unchanged. The game controls relationship progression through explicit
relationship-update commands; the engine does not add friendship stages or
relationship deltas.

```swift
if let chairDefinitionID = ItemDefinitionID("basic-chair"),
   let chairInstanceID = ItemInstanceID("living-room-chair"),
   let sitInteractionID = InteractionDefinitionID("sit")
{
    let chairDefinition = ItemDefinition(
        id: chairDefinitionID,
        identity: ItemIdentity(name: "Basic Chair", itemTypes: .chair),
        signals: [],
        interactions: [
            try InteractionDefinition(
                id: sitInteractionID,
                name: "Sit",
                advertisedBenefits: [
                    MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 0.5)
                ],
                motiveEffects: [
                    MotiveSignal(motiveType: .fun, strengthPerSecond: 0.25)
                ],
                durationSeconds: 60
            )
        ]
    )
    let catalog = try ItemDefinitionCatalog(definitions: [chairDefinition])
    let placedChair = PlacedItem(
        id: chairInstanceID,
        definitionID: chairDefinitionID,
        position: GridPosition(x: 2, y: 3)
    )
    let offers = try catalog.interactionOffers(for: placedChair)
}
```

## Needs, interactions, and autonomy

Motives represent immediate needs whose values change over simulated
time. Item definitions now provide interaction offers and distinguish
their advertised motive benefits from their actual motive effects.
Eligibility checks and pure autonomy ranking are implemented as separate
systems. Actions progress as explicit values, and per-second motive
effects are applied by pure action transitions.

An autonomy policy should inspect a snapshot of relevant Sim state and
viable interaction offers, then return a decision or ranked candidates.
It should not perform movement or mutate authoritative simulation state
as a side effect of scoring. Player commands and autonomous choices
should ultimately use the same action execution model, while selection
policy determines which action is chosen.

The motive value scale is 0–100, with lower values representing greater
need. The first-pass continuous urgency formula and positive-score
usefulness cutoff are documented above. Decay rules and command precedence
remain game-specific policy.

## Content packs

Base content, expansions, and mods all load as content packs, so the engine
treats them the same way. The XML readers ignore unknown elements, attributes,
and text so content for a newer engine still loads when its known parts are
valid. An unpacked pack is a folder:

```text
my-mod/
  pack.xml         manifest (schema/pack.xsd)
  items.xml        optional item definitions (schema/pack-items.xsd)
  scripts/eat.rob  Robusta scripts named by interactions
```

- **Manifest.** `ContentPackManifest` holds a `ContentPackID`, a name, the
  pack format `version` (this engine reads version 1), the packs it depends
  on, and the definitions it overrides. A mod's own release version is not
  part of the manifest.
- **Loading.** `ContentPack(loadingFrom:)` reads a pack through a
  `ContentSource`. `DirectoryContentSource` reads an unpacked folder and
  rejects absolute paths and paths that leave the folder, including through
  symbolic links. Games can supply
  their own source, for example for an archive. Every script an interaction
  names is compiled when the pack loads, and file problems are reported as
  `ContentPackError.invalidFile` with the file's path. Other files stay
  available through the pack's `source`, so extensions such as SWAF can read
  their own data.
- **Composition.** `ContentComposer.compose` builds one
  `ItemDefinitionCatalog`. The game supplies the load order; the composer
  keeps it, except that each pack moves after its dependencies. Missing
  dependencies, cycles, and duplicate packs are errors.
- **Namespacing and overrides.** An item written as `fridge` in pack `mod`
  becomes `mod:fridge`. An item written with another pack's prefix, such as
  `base:fridge`, replaces that definition. The manifest must declare it as an
  override, the target must be a direct or indirect dependency, and a
  declared override must be defined. When several packs override one
  definition, the latest in load order wins and the composition lists an
  `OverrideConflict`. `owner(of:)` reports which pack's content is in use,
  and `dependents(of:)` lists the packs that rely on a pack.

### Lot layouts

`LotLayout` is the starting point for a lot: its size, an
optional household, items placed by qualified definition ID, and the Sims
who start there, each with an ID, a display name, a position, and complete
starting motives. It parses XML matching `schema/lot.xsd` and
rejects a non-positive size, duplicate item or Sim IDs, empty names, and
unknown or missing motives. `makeState(lotID:catalog:missingContent:)`
builds a validated `SimulationState`: every Sim starts standing on the lot,
in the layout's household. A placement whose definition isn't loaded is an
error by default; with `MissingContentPolicy.skip` it is left off and
returned in `skippedItems`, so the game can tell the player. A layout is not
a save of a running simulation.

### Script health

`SimulationSession` tracks failing interaction scripts in `contentHealth`,
following its `ScriptFailurePolicy` (by default a 60-second cooldown, three
failures, and three broken interactions per pack). Health is tracked per
interaction of an item definition, so every placed instance and every Sim
share one record.

1. A script failure starts a cooldown and emits `interactionCoolingDown`.
   Free will skips the interaction until the cooldown ends; player commands
   may still retry it. A successful run clears the failure count.
2. When failures in a row reach the threshold, the script is disabled
   (`scriptDisabled`) and the interaction uses its written effects. An
   interaction without written effects is disabled instead
   (`interactionDisabled`).
3. When enough interactions from one pack have broken, the pack is disabled
   (`packDisabled` with `.failingInteractions`), followed by every pack that
   depends on it (`.dependencyDisabled`). Their items stay on lots but offer
   nothing. This requires a session created from a `ContentComposition`.

Commands for disabled interactions or packs are rejected with
`SimulationSessionError.interactionDisabled` or `.packDisabled`. Running
actions on disabled content fail with `.itemUnavailable` right after the
commands phase. Cooldowns count down by each step's elapsed time.
`ContentHealth` is `Codable`: the game saves it and passes it back to the
session, which rejects invalid saved values. Disabled content stays disabled
until the player sends `enableInteraction` or `enablePack`; enabling a pack
also restores the packs disabled because of it and clears their history.
Enabling a pack that isn't disabled is a deliberate reset: it clears its
interactions' failures, cooldowns, and disabled scripts, and still reports
`packEnabled`.
A disabled pack that overrode another pack's item leaves that item inert;
recomposing without the pack at the next load restores the original.

## Pluggable extensions

Buffs provide a place for passive or contextual effects without making
the needs system depend on a particular extension. The contract is:

- **Inputs.** A `BuffRule` receives a read-only `BuffContext`: one Sim's
  state, its current lot (if any), and the item catalog.
- **Outputs.** A rule returns per-second `MotiveSignal` values, or none when
  it does not apply. `BuffSystem.evaluate` rejects non-finite signals,
  attributes the rest as `BuffEffect` values, and applies them over the
  elapsed time.
- **Timing.** `SimulationSession` evaluates buffs in the `buffs` phase,
  after motive decay and before offer generation, so autonomy reads
  buffed motives. Buffs see positions from before that step's movement.
  For each Sim with effects, the step emits `buffsApplied` followed by
  `motivesChanged` when the values differ.
- **Ordering.** `BuffRuleSet` rejects duplicate `BuffID` values and runs
  rules in ID order. Sims are processed in stable-ID order. All signals are
  summed before clamping, so motive results do not depend on rule order.
- **Idempotency.** Rules must be pure and hold no state. Evaluating the same
  context returns the same result, each rule applies once per step, and
  zero elapsed time reports effects without changing motives.

Timed buffs cover effects that last a limited time, such as a "Fulfilled"
mood after a wish. A `TimedBuff` has a `BuffID`, per-second signals, and the
seconds remaining; it is instance state stored in `SimStateData.timedBuffs`,
at most one per ID. The `applyBuff` command starts one and emits
`timedBuffApplied`; applying an ID that is already active restarts it rather
than stacking. In the `buffs` phase each timed buff applies only for its
remaining time, after rule effects, and is removed with a
`timedBuffExpired` event when it runs out. Timed buffs work without any
buff rules.

Buffs are optional: a session created without a rule set applies none and
emits no buff events. `AmbientBuffRule` applies the signals of every
`.ambient` item on the Sim's lot within a Manhattan radius, visiting items
in instance-ID order; hybrid items, such as an ambient stereo that also
offers interactions, qualify.

### Wants and fears

Wants and fears (SWAF) give the player goals and let a Sim communicate what
it cares about. They ship as a separate library product, `MotiveEngineSWAF`
(`Sources/MotiveEngineSWAF/`), built only on the core's public API. A game
that does not want them depends on `MotiveEngine` alone. SWAF observes the
simulation: it reads motives and step events but never changes motives,
actions, or free will.

- **Content.** A `WantFearCatalog` holds `WantFearDefinition` values, parsed
  from XML matching `schema/swaf.xsd`, along with lifetime-want definitions.
  Each short-term entry has a stable ID, a want or fear kind, a player-facing
  name, a trigger, roll weights, and one reward-point value.
- **Tags.** Aspirations, life stages, traits, hobbies, seasons, and recent
  events are game-defined `SWAFTag` values on the Sim's
  `AspirationProfile`. Entries can require tags and add weight for others;
  the engine only compares them.
- **Rolling.** An entry's weight is its base weight, plus its tag weights,
  plus each motive weight times that motive's urgency
  (`(100 - level) / 100`), so a tired Sim tends to roll a want to sleep.
  Draws are weighted, without repeats, visit candidates in ID order, and use
  a seed stored in `AspirationState`, so a seed always gives the same board.
- **Board.** The profile sets want and fear slot counts (four and three by
  default) and a lock limit (one by default). `AspirationSystem.reroll`
  replaces every unlocked slot; the game decides when, such as on waking or
  visiting a community lot. Locked entries survive rerolls until fulfilled.
  A saved board can be restored through the `AspirationState` initializer.
- **Triggers.** `observe` fulfills entries from completed interactions in a
  step's events and from motives below a level. `report` handles named game
  events, such as a promotion, and `fulfill` completes one entry directly.
  Each fulfilled slot is rerolled once, never to the same entry.
- **Targets.** A board entry can be bound to one Sim or placed item through
  `AspirationSystem.setTarget`. Game-event triggers accept either target;
  completed-interaction triggers accept a placed item and match its exact
  instance ID; motive thresholds cannot be targeted. Untargeted entries remain
  wildcards. The game explicitly cancels or retargets an entry if its target
  leaves the world.
- **Scores.** Each entry has one nonnegative reward-point value. A fulfilled
  want adds it to the 0–100 aspiration bar and reward balance; a realized fear
  subtracts it from both. The bar remains clamped and `decay` lowers it over
  time. A profile can let fear losses take the reward balance below zero, or
  stop tracking the bar while reward points still change. A want related to
  the selected lifetime goal's event and target earns 50% extra reward points;
  fears and the aspiration bar do not receive this bonus.

- **Wish mode.** Profile options support promised wishes: no fear slots,
  no aspiration tracking, `requiresPromise` so only locked (promised)
  entries can be fulfilled, and `offerLifetimeSeconds` so `advance` removes
  unpromised entries that reach that age. An expired slot stays empty until
  the next reroll. `cancel` removes any entry. The lock limit is the number
  of wishes that can be promised at once. A profile's `fulfillmentBuff` is
  a `TimedBuff` granted whenever a want is fulfilled. SWAF does not apply it:
  the update's `commands` carry `applyBuff` commands for the game to pass to
  the next session step.
- **Memories.** An `AspirationState` stores notable facts explicitly reported
  by the game as `SWAFMemory` values, in report order. Each record has a
  per-Sim occurrence ID, a game-defined event ID, and optional related Sim
  and item IDs. Games can read the history; duplicate occurrence IDs in one
  Sim's history are rejected. Step events are not automatically copied into
  memories.
- **Lifetime wants.** A Sim can have one selected lifetime want, separate from
  the rerollable board. A definition counts memories with one game-event ID
  and a required occurrence count; the selection can filter those memories
  by a related Sim or item. All matching memories in the history count,
  including those recorded before selection. Progress is computed from
  history, not stored as a counter. Recommendation tags suggest goals but
  never restrict selection. Completion is reported when a newly selected
  goal is already satisfied or when a memory first meets its requirement. The
  completed goal remains selected until the game explicitly replaces it.

NewbieHouse shows the boundary between game policy and SWAF. It loads
`Examples/NewbieHouse/swaf.xml`, keeps one `AspirationState` per Sim, and
defines its own friend (60) and best-friend (85) thresholds. A completed
conversation raises both directed relationship values through session
commands. When a value crosses a threshold, the example reports a game event,
records a targeted memory for the milestone, and lets the matching want or
fear update the board and scores. The engine never changes relationships on
its own, and SWAF never learns how the example defines friendship.

Operations are pure: each returns a new state and ordered
`AspirationEvent` values, and leaves the state unchanged on error. Lifetime
wants report their updates through ordered `LifetimeWantEvent` values.

Robusta is an independent scripting subsystem for authorable behavior.
It connects to item interactions through a narrow, typed boundary:
`InteractionScript` compiles a program once, and
`InteractionScriptSystem.evaluate` runs it against an
`InteractionScriptInput` built from a Sim and an offer. Scripts read
immutable inputs such as `sim.hunger` and `interaction.duration`, and
report effects only by calling `effect.fulfill(motive, strengthPerSecond)`.
The engine validates those calls into `MotiveSignal` values; scripts never
read or write authoritative state. Evaluation is pure and deterministic.
The session runs an interaction's script once when its action starts. See the
[Robusta README](../Sources/MotiveEngine/VM/README.md#host-boundary) for
the full input table and error behavior.

## A gradual implementation path

1. [x] Complete and test the current value-level motive and item primitives.
2. [x] Add eligibility requirements and contextual offer generation without
   coupling definitions to lot state.
3. [x] Implement pure motive-urgency and opportunity-scoring systems over
   the advertised benefit data.
4. [x] Define interaction execution and apply effects separately from offer
   scoring.
5. [x] Represent action source, activity, and transitions as explicit state
   and testable transformations.
6. [x] Define event and extension contracts for buffs and aspirations.
7. Coordinate systems through explicit simulation phases and snapshots.
8. Integrate movement, lot/household state, and the scripting boundary
   (scripts run when actions start).

Each step should preserve working behavior, add focused tests, and
document user-facing APIs once they are supported.
