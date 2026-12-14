# Yamanote: Sims Together and Shared Goals

## Intent

Implement Yamanote's Sim-to-Sim interactions and relationships, and bring
NewbieHouse up to date by showing social milestones through `MotiveEngineSWAF`.
Unify the per-entry scoring value used for wishes, wants, and fears while
keeping one profile-driven system that can express different game styles.
NewbieHouse should demonstrate that friendship goals can be fulfilled by
player-directed or naturally occurring simulation events, and that meaningful
relationship milestones become targeted SWAF memories.

## Goals

- Let interaction offers target another Sim, using the planned `sim` modifier.
- Run a social interaction as one coordinated action involving both Sims.
- Keep both participants unavailable for other actions for the shared action's
  lifetime, and apply its effects to both.
- Add validated, directed relationship state between Sims.
- Let social interactions improve the `social` motive according to the
  relationship with the other participant.
- Give each want or fear one point value that updates the aspiration meter and
  reward balance, with profile-controlled fear and negative-balance behavior.
- Award a 50% reward-point bonus when a fulfilled want is related to the
  selected lifetime goal.
- Let profiles express both no-fear wish gameplay and fear-enabled want
  gameplay without separate scoring systems or a protocol abstraction.
- Update NewbieHouse to load its standalone SWAF catalog and record meaningful
  relationship milestones, such as becoming friends or best friends, as
  memories and event-triggered wants or fears related to the other Sim. Use
  those memories to demonstrate lifetime goals and related-want scoring.

## Non-goals

- Add Sim-to-Sim interaction definitions to content packs; SWAF stays a
  standalone catalog, and pack integration remains separate Nishi-Kyushu work.
- Add UI, player input handling, a relationship editor, or a general social
  conversation system.
- Add world editing, save-file serialization, or restorable running actions.
- Make SWAF a dependency of the core engine or automatically turn every
  conversation or simulation event into a SWAF memory.
- Put game-specific relationship labels or milestone thresholds in the core.
- Add a public rules protocol or separate implementations for wish and
  aspiration styles; their differences are profile settings, not separate
  algorithms.

## Constraints

- Motive Engine remains deterministic, render-agnostic, value-based, and free
  of new external dependencies.
- A social action must be advanced once and committed atomically for both
  Sims. A failure must not leave the participants or their state out of sync.
- Relationships are directed: each Sim has a separate value toward the other.
- SWAF remains an optional product built only on the core's public API. The
  example may depend on both products.
- The aspiration meter remains a separate 0–100 state value with its existing
  decay. A single per-entry `rewardPoints` amount updates that meter and the
  reward-point balance by the same base amount; fear losses lower both.
- The reward-point balance may fall below zero only when its profile permits
  fear losses to do so. The aspiration meter remains clamped to 0–100.
- Related-want scoring adds 50% of the base reward-point amount, rounded down
  to a whole point, to the reward-point balance only. It does not change the
  aspiration meter or apply to fears.
- Existing lot layouts remain valid without relationship data. The current
  per-Sim `relationship` attribute has no target and is explicitly ignored;
  its meaning must not be silently repurposed.
- SWAF catalog entries use one score amount instead of separate aspiration and
  reward-point amounts. Keep the existing version-1 catalog format without
  adding a root version attribute; legacy catalogs using `aspiration` are not
  migrated because the format is not in use.
- New content remains validated and documented in its schema, examples, and
  modding guide. Public API changes, the SWAF format boundary, and new public
  enum cases must be called out and all in-repository exhaustive switches
  updated.

## Approaches

1. **Coordinated actions and one profile-driven goal system (selected).**
   Represent a social interaction once with both participants, and express
   wish/aspiration differences through a shared profile. This avoids duplicate
   action and scoring logic while keeping one source of truth, at the cost of
   public API and SWAF content-format changes.
2. **Paired actions and protocol-based goal rules.** Store linked action values
   on both Sims and delegate goal behavior to public rule protocols. This
   provides explicit extension points but duplicates action lifecycle state
   and adds type, restoration, and content-decoding complexity for differences
   that are currently configuration.
3. **Example-only social behavior or separate goal systems.** Keep the engine
   unchanged and implement conversations in NewbieHouse, or duplicate wish and
   aspiration operations. The first fails to implement Yamanote; the second
   splits shared fulfillment and memory behavior.

The coordinated action and profile-driven system are selected. One shared
action lifecycle handles both Sims; one shared goal system handles both
gameplay styles. Profiles configure fear slots, promises, aspiration tracking,
and whether fear losses may make the reward balance negative.

## Design decisions

- Social offers target a concrete Sim rather than a placed item. The target is
  distinct from the acting Sim and must exist in the same simulation.
- The two participants share one action lifecycle. Both are reserved while it
  is running, both receive its configured social effect using their directed
  relationship toward the other, and completion, interruption, or failure
  updates both consistently.
- Relationships are directed and validated as state rather than inferred from
  an unpaired number on an individual Sim. Initial relation data must identify
  both the source Sim and the target Sim. Values use a bounded 0–100 scale.
- A social interaction scales each participant's authored social-motive effect
  by that participant's directed relationship toward the other Sim
  (`relationship / 100`). Relationship values do not change automatically;
  games own relationship progression and update values through an explicit
  game policy.
- The acting Sim routes to a free tile next to the target, who stays in place.
  Both are reserved when the coordinated action starts, including while the
  actor is travelling.
- NewbieHouse defines friend and best-friend thresholds as game policy. When a
  directed relationship crosses one of those thresholds, the game reports a
  corresponding event and records one SWAF memory for that Sim, linked to the
  other Sim. Ordinary conversations are not memories. Dropping below a
  friendship threshold can report the opposite milestone for a fear.
- Friendship wants and fears use ordinary game-event triggers. They can
  fulfill naturally when NewbieHouse reports a milestone or be pursued through
  a player-directed social interaction. Wish-style profiles can have no fears;
  want-and-fear profiles may include them. Lifetime-goal recommendation tags
  remain suggestions and do not restrict which goal the game can select.
- A want is related to the selected lifetime goal when its game-event trigger
  uses the same event ID counted by that goal and, when the goal has a target,
  the want has the same target. Fulfilling that want awards 50% extra
  `rewardPoints`, rounded down; fears and the aspiration meter get no bonus.
- Each entry has one `rewardPoints` amount. Fulfilling a want adds that amount
  to the aspiration meter (when tracked) and reward balance. Realizing a fear
  subtracts it from both; the meter remains clamped to 0–100, and the profile
  decides whether the reward balance may go negative.
- NewbieHouse loads a standalone `swaf.xml`, manages one shared per-Sim goal
  state, reports targeted relationship milestones, and derives lifetime-goal
  progress from the resulting memories. Memories remain general game-reported
  facts. The core does not import or call SWAF.
- Lot layouts gain an optional explicit relationship-pair section. Existing
  layouts without it remain valid, and the old unpaired `relationship`
  attribute remains ignored rather than being assigned a new meaning.
- NewbieHouse remains a runnable, deterministic terminal example. Its output
  should make social actions, friendship milestones, fear/want scoring, and
  SWAF memories understandable without requiring a UI.

## Compatibility and API changes

The unified entry score intentionally removes the old distinction between
`aspirationPoints` and `rewardPoints`. Those values can differ in existing
catalogs, so silently selecting one would change existing content behavior.
Keep the current version-1 XML shape and remove the `aspiration` attribute;
legacy catalogs that still supply it are rejected by normal content
validation. No migration path is needed because these catalogs are not in use.
This is a deliberate pre-alpha content break; update the schema, example, and
modding guide together.

The public profile/state/system names should describe the shared goal model
rather than a single gameplay style. Keep source-compatible aliases for the
existing `Aspiration*` names where their meaning remains accurate. The
`AspirationState.aspiration` value remains available as the bounded meter.

## Left to the builder

- Choose the smallest public representation for Sim-targeted offers and a
  shared action that fits the existing offer, command, routing, and event
  model. Keep the two-party action canonical and make participant availability
  derivable or validated.
- Decide how the acting Sim reaches the target using the current grid router,
  without moving or reserving the target inconsistently.
- Choose the smallest validated relationship and shared-action value types
  that fit current public APIs. Reject missing Sims, duplicate directed pairs,
  out-of-range values, and non-finite arithmetic.
- Keep relationship progression game-controlled. Do not add authored
  relationship deltas, engine-defined friendship stages, or a broader
  relationship progression system. Provide only the state operation or
  command needed for a game to update its own directed values.
- Preserve old lot layouts and make any new relationship section optional.
  Update `schema/lot.xsd`, its decoded example/test, `docs/modding.md`, and the
  example layout together if lot content is extended.
- Update `Package.swift` so NewbieHouse depends on `MotiveEngineSWAF`, while
  keeping the core target independent of SWAF.
- Use one shared goal profile/state/system. Preserve the aspiration meter and
  its decay, remove the per-entry `aspiration` field, and use one
  `reward-points` amount for the meter and reward balance.
- Allow a profile to permit negative reward balances from fears; keep the
  default nonnegative and keep the aspiration meter clamped. Preserve
  unpromised event-triggered fulfillment when the profile allows it.
- Match related wants to the active lifetime goal's event and target, apply
  the 50% bonus to reward points only, and use integer division for the bonus.
- Add focused tests for two-party eligibility, movement, reservation,
  completion, interruption/failure, relationship validation and scaling,
  unified scoring, profile-dependent negative fear balances, the related-want
  bonus, and the SWAF example path. Prove failed commands/steps leave both
  participants unchanged.
- Update the version-1 SWAF XML schema and example to use one
  `reward-points` field, test rejection of the removed `aspiration` attribute,
  and document the pre-alpha content break.
- Update architecture, modding, roadmap, and scorecard documentation to
  describe only verified behavior, including the Nishi-Kyushu related-wish
  item completed here, and run the example after building and testing.
