# Targeted and Lifetime Wants

## Intent

Extend the optional `MotiveEngineSWAF` product with a per-Sim memory history,
wants and fears that refer to a particular Sim or item, and persistent
lifetime wants/wishes. Memories give the game a visible history and provide
the durable facts from which lifetime-goal progress is derived, avoiding
separate progress counters. The player-facing system should make Sims' goals
more relatable without making SWAF responsible for UI or player input.

## Goals

- Let a board entry refer to a concrete Sim or item, not only an item
  definition or interaction definition.
- Keep target references stable while an entry remains on the board.
- Add a separate lifetime-goal state with progress tracked by SWAF from
-  matching the Sim's memories.
- Record meaningful, game-reported facts in a per-Sim history that games can
  read.
- Let games recommend lifetime goals from aspiration/personality-like tags
  while allowing the player to choose a goal outside those recommendations.
- Allow the game to choose whether a completed lifetime goal is replaced,
  and let the game/player choose any replacement.
- Keep one active lifetime goal per Sim.
- Preserve the current player-controlled lock/promise behavior for short-term
  board entries.

## Non-goals

- Add UI, player input handling, or autonomous Sim decisions.
- Load SWAF definitions from content packs; standalone SWAF XML remains the
  content source for this work.
- Add a general-purpose quest or scripting system.
- Record every low-level simulation event as a memory.
- Change core simulation behavior or make SWAF a required dependency.

## Current behavior and constraints

`MotiveEngineSWAF` owns per-Sim want/fear boards, definitions, scoring, and
pure state updates. Definitions can match game events, completed
interactions, or low motives. A completed-interaction trigger can match an
item or interaction definition, but not a specific item instance or Sim.
Rolling uses tags and motive urgency; required tags can exclude a definition.

Board entries may be locked to survive rerolls. In wish mode, the existing
`requiresPromise` profile setting means only locked entries can be fulfilled.
`offerLifetimeSeconds` ages and expires unlocked entries. These are
short-term board mechanics and remain separate from lifetime-goal persistence.

Core `SimulationEvent` values report changes from one step, such as motive,
action, and lot updates. They are not a durable life history. SWAF will accept
explicitly reported notable facts as memories instead of retaining every
simulation event.

The package is render-agnostic, deterministic, value-based, and has no
external dependencies. SWAF can depend only on Motive Engine's public API.
Operations should remain pure, deterministic, and leave state unchanged on
error. Existing XML catalogs must continue to load.

## Approaches

1. **SWAF memory history with separate lifetime-goal state (selected).** Share
   suitable definitions and evaluation, keep lifetime goals separate from
   the rerollable board, and derive their progress from a per-Sim memory
   history in SWAF. This gives games one durable source for both displayed
   memories and goal progress while keeping the core unchanged.
2. **Separate lifetime-goal and memory systems.** Keep independent goal
   progress alongside a history for display. This isolates the systems but
   duplicates facts and can let the visible history disagree with progress.
3. **Put memories in core Motive Engine.** Make history available to games
   without SWAF, but expand core state and API for a feature currently needed
   by the optional SWAF product.

Treating a lifetime goal as merely a locked board entry was rejected: that
would make persistence depend on short-term lock limits and reroll rules.

## Design decisions

- Targeted wants and fears are board entries bound to concrete Sim or item
  identities. Motive Engine does not choose a target; the game supplies the
  target identity through SWAF's value-based API. The game may use player
  input or its own rules to decide which target to supply.
- SWAF stores per-Sim memories of notable facts explicitly reported by the
  game. Games can read the history, but do not edit or remove individual
  records through this API. Each occurrence has a stable ID; reporting an ID
  already in that Sim's history is a typed error, while distinct occurrences
  with identical content remain separate memories.
- Lifetime Wants and Lifetime Wishes share one high-level model: a durable
  major goal with progress, distinct from short-term board entries. The game
  may use tags to recommend goals, but a player's selection is not restricted
  to those recommendations.
- Lifetime-goal progress is derived from matching the Sim's memories; SWAF
  does not keep a second copy as counters. The game reports notable facts,
  SWAF records them, and goal completion is reported through ordered events.
- A completed lifetime goal stays visible as completed until replaced. Its
  completion is recorded in memory, and each Sim has at most one active
  lifetime goal. A game-controlled policy determines whether another may be
  selected. When replacement is allowed, SWAF exposes available goals and
  tag-based recommendations; the game presents them and supplies the player's
  selection. The player may choose outside the recommendations.
- If a targeted board entry's target is no longer available, the entry is not
  silently fulfilled or removed. The game explicitly cancels or reassigns it;
  memory records that refer to the target remain in history.
- Short-term locks/promises remain the player's explicit commitment. SWAF
  never decides to lock or promise an entry on its own.

## Constraints for the builder

- Keep target identity and progress in values that can be restored by a game;
  validate missing or mismatched definitions, targets, and progress as typed
  errors.
- Keep each memory's stable event identity and relevant Sim/item references
  sufficient to match lifetime goals and display the record.
- Reject a repeated occurrence ID with a typed error so progress cannot count
  the same reported event twice.
- Do not create memories from every `SimulationEvent`; only explicit
  game-reported notable facts enter the history.
- Do not silently discard memories or targeted entries when a referenced
  target is removed; leave targeted-entry cancellation or reassignment to the
  game.
- Keep recommendation tags distinct from hard eligibility requirements so a
  player can choose an unrecommended lifetime goal.
- Preserve current catalog examples and decoding behavior. Update the SWAF
  schema, example, modding guide, and focused decoder tests for any new
  content fields.
- Document any public API or public-enum changes and update exhaustive
  switches in the example. Do not widen Motive Engine core access for SWAF.
- Leave content-pack integration, roadmap estimates, and scorecard changes
  for the implementation change once scope is finalized.

## Left to the builder

- Choose the smallest typed representation for concrete targets and
  memories that supports goal matching and display without introducing a
  general-purpose objective language.
- Decide which memory fields and matching rules are needed by goals and
  games; derive progress from the memory records rather than stored counters.
- Define the typed errors and updates for duplicate memory IDs, target
  cancellation, and lifetime-goal completion.
- Keep the public API additive where practical; identify any unavoidable
  source-compatibility break before implementation.
