# Motive Engine roadmap

> **Last reviewed:** 2026-12-14 · **Last updated:** 2026-12-17 · **Change:** minor (DocC guides and tutorials for both libraries) · **Stage:** alpha

Forward-looking: where the engine stands, what blocks the next stage, and
what comes next. Measured numbers and verified checklists are in the
[scorecard](./scorecard.md); how the systems work is in the
[architecture overview](./architecture.md).

Keep it current: when work lands, update its milestone row and checklist,
re-estimate what remains, and add a line to the revision history.

Milestones through Nishi-Kyushu, plus Akita and Yamagata, are named after
Shinkansen routes. With those used up, later milestones are named after
regular JR lines. The names are labels, not claims about speed or release
dates. Estimates are rough hours for one developer and are
re-measured when a milestone lands.

## Alpha gate

Alpha means a game could use the engine for a basic needs-driven life
simulation: each core workflow below works end to end through the public
API. A row blocks alpha only when a game cannot complete that workflow at
all. Missing depth or a clumsy path is `partial, not blocking`, which makes
it a beta item.

| Core workflow | Works end to end? | Evidence | Hours to pass (est.) |
|---|---|---|---|
| Author and load content: items, interactions, scripts, mods | yes | Content packs with manifests, dependencies, overrides, and scripts compiled at load; broken scripts escalate instead of stopping the game | 0 |
| Build a world of Sims, households, and lots | yes | Validated `SimulationState` with stable IDs, positions, and occupancy | 0 |
| Run the simulation: free will, player commands, movement, actions | yes | `SimulationSession` with routing, capacity, buffs, and scripted effects; the NewbieHouse example | 0 |
| Observe what happened | yes | Ordered snapshots and typed events for every change | 0 |
| Sims socialize with each other | yes | `SimulationSession` supports Sim-targeted offers, two-party reservations, directed relationships, and relationship-scaled social effects; NewbieHouse reports friendship milestones to a standalone SWAF catalog | 0 |
| Save and reload a game in progress | partial, not blocking | Content health is `Codable`. World state can be rebuilt through public initializers but isn't `Codable`, and a Sim mid-interaction can't be restored | 8–15 |
| Change the world while it runs: build, buy, arrivals, departures | partial, not blocking | Possible only by building a new session from an edited state; no commands to place items, add Sims, or move Sims between lots | 12–25 |
| Daily rhythm: sleep and posture | partial, not blocking | A bed works as an energy item, but there is no day clock, sleep state, or posture change from chairs and beds | 20–40 |

**Result: alpha.** Each blocking workflow works through the public API. The
three partial rows are the first beta items.

## Current focus

In order:

1. **Finish Yamagata:** choose the packed pack format (Phase 4) and report
   source lines in script errors (Phase 5).
2. **Make games saveable** (Sobu): `Codable` world state and restorable
   actions.
3. **Measure the session** (Akita): benchmark a full step, pack loading, and
   script runs, then generate and check the scorecard in CI.

Deferred by the owner: the packed pack format, which is decided in Yamagata
Phase 4.

## Milestones

"Done" is the share of the milestone's checklist below that is complete.
"Remaining" estimates the open items only.

| Route | Milestone | Done | Remaining (h, est.) | Notes |
|---|---|---:|---:|---|
| Tokaido | Tested foundations | 100% | 0 | Motives, clamping, decay, release workflow |
| Sanyo | Content separate from instances | 100% | 0 | Definition and instance IDs, catalog, content packs |
| Tohoku | Interaction offers | 86% | 6–12 | Missing: offers that depend on context beyond posture |
| Hokuriku | Eligibility | 80% | 6–12 | Missing: requirements on actor state, item state, and availability |
| Joetsu | Free will | 100% | 0 | Urgency scoring, stable ties, usefulness cutoff |
| Kyushu | Action execution | 100% | 0 | Start, progress, completion, interruption, failure |
| Hokkaido | Simulation phases | 100% | 0 | World state, phase order, routing, capacity, session |
| Nishi-Kyushu | Optional extensions | 92% | 8–16 | Buffs, scripts, targeted SWAF, memory-backed lifetime wants, and related-wish scoring. Remaining: wants and fears in packs |
| Akita | Measure before optimizing | 33% | 10–20 | Four benchmarks. Missing: session benchmarks, scorecard in CI; storage changes only if measured |
| Yamagata | Content packs, safely | 60% | 14–32 | Packs and script health done. Missing: packed format, script line numbers |
| Yamanote | Sims together | 100% | 0 | Sim interactions, directed relationships, and NewbieHouse milestones through SWAF |
| Sobu | Save and change the world | 0% | 20–40 | `Codable` state, restorable actions, editing a running world |
| Joban | Daily life | 0% | 20–40 | Day clock, sleep, posture changes |
| | **Total** | | **≈ 84–172** | |

## Upcoming work, ranked

| Rank | Work | Milestone | Estimate (h) |
|---|---|---|---|
| 1 | Packed pack format and script line numbers | Yamagata | 14–32 |
| 2 | `Codable` world state and restorable actions | Sobu | 8–15 |
| 3 | Session benchmarks and the scorecard in CI | Akita | 10–20 |
| 4 | Editing a running world, moving Sims between lots | Sobu | 12–25 |
| 5 | Day clock, sleep, and posture | Joban | 20–40 |
| 6 | Wants and fears loaded from content packs | Nishi-Kyushu | 8–16 |
| 7 | Contextual offers and broader eligibility | Tohoku, Hokuriku | 12–24 |

Beta needs the ranked work, about 84–172 hours.

## Milestone checklists

### Tokaido: Tested foundations

- [x] Keep the core render-agnostic and document the architecture.
- [x] Add a public `/docs` entry point and architecture overview.
- [x] Expose complete, validated motive snapshots and decay-rate tables.
- [x] Apply motive decay and fulfillment as pure transformations.
- [x] Test bounds, invalid input, clamping, and lowest-motive ties.
- [x] Correct grid bounds, ambient detection, and household sleep tracking.
- [x] Release archives from `rel/*` and `release/*` after `swift test`.

### Sanyo: Content separate from instances

- [x] Stable, content-supplied definition and instance IDs.
- [x] Reusable item content separate from placed-item identity and position.
- [x] An indexed definition catalog that rejects duplicate IDs.
- [x] Several placed instances share one definition.
- [x] Catalog composition, overrides, and content loading, as content packs.

### Tohoku: Interaction offers

- [x] Reusable interaction definitions with stable IDs.
- [x] Advertised benefits kept separate from applied effects.
- [x] Instance-specific offers from a definition and a placed item.
- [x] Reject empty names, non-finite strengths, and duplicate interaction IDs.
- [x] Document offers as candidates, not proof of eligibility.
- [x] An optional required-posture requirement.
- [ ] Offers that depend on wider context as more requirements arrive.

### Hokuriku: Eligibility

- [x] Typed posture requirements and actor and item availability snapshots.
- [x] Capacity and occupancy as explicit snapshot data.
- [x] Explicit reasons when an offer is unavailable.
- [x] Tests without a running simulation.
- [ ] Requirements on actor state, item state, and interaction availability.

### Joetsu: Free will

- [x] Continuous motive urgency and a positive-score usefulness cutoff.
- [x] Score eligible offers from motives and advertised benefits.
- [x] Deterministic tie-breaking and a defined result when nothing is useful.
- [x] Explainable rankings that don't change simulation state.
- [x] Player commands and free will kept separate from execution.

### Kyushu: Action execution

- [x] Action state, progress, completion, interruption, and failure as values.
- [x] Effects applied by systems, separately from scoring.
- [x] Player commands and free will share one action model.
- [x] Transitions and effects tested with pure inputs and outputs.

### Hokkaido: Simulation phases

- [x] Validated Sim, lot, and household state keyed by stable IDs.
- [x] A declared phase order with data ownership and write order.
- [x] Deterministic snapshots and structured step events.
- [x] Routing to free tiles around blocking items and other Sims.
- [x] Item capacity, reserved by active actions.
- [x] A deterministic, value-type session coordinating every phase.
- [x] Concurrency kept outside the session.

### Nishi-Kyushu: Optional extensions

- [x] Buffs: inputs, outputs, timing, ordering, and idempotency.
- [x] Timed buffs, such as a "Fulfilled" mood after a wish.
- [x] Wants and fears (SWAF) as an optional extension.
- [x] SWAF shipped as the separate `MotiveEngineSWAF` product.
- [x] Wish-style promised entries: promises, expiring offers, cancellation.
- [x] A typed boundary between Robusta and item interactions.
- [x] Interaction scripts run by the session when actions start.
- [x] Simulations work with every optional extension absent.
- [x] Wants and fears that target a specific Sim or item.
- [x] Memory-backed lifetime wants with tag-based recommendations and explicit
  game-controlled replacement.
- [x] Bonus points for wants related to the selected lifetime want.
- [ ] Wants and fears loaded from content packs, namespaced like items.

### Akita: Measure before optimizing

- [x] Benchmark representative workloads before changing storage.
- [ ] Benchmark a full session step, pack loading, script runs, and SWAF
  rolls; generate the scorecard and check it in CI.
- [ ] Consider batched or structure-of-arrays storage only if measurements
  justify it, preserving behavior and public types.

### Yamagata: Content packs, safely

- [x] Phase 1: typed script failures, and invalid `effect.fulfill` calls
  rejected at load when detectable.
- [x] Phase 2: content packs with manifests, dependencies, a game-supplied
  load order, namespaced IDs, declared overrides, reported conflicts, and
  unpacked folders read through a content source.
- [x] Phase 3: script health. Cooldowns, falling back to written effects,
  disabling interactions and packs with their dependents, saved health, and
  re-enabling by the player.
- [ ] Phase 4: choose and support a packed pack format.
- [ ] Phase 5: report source line numbers in Robusta runtime errors.

### Yamanote: Sims together

- [x] Sims offer interactions to other Sims (the `sim` modifier).
- [x] Two-party actions that occupy and affect both Sims.
- [x] Relationships between Sims as validated, game-updated state.
- [x] The `social` motive filled by other Sims, scaled by relationship.
- [x] NewbieHouse demonstrates Sim interactions, meaningful relationship
      milestones, and SWAF memories.

Relationship values are not yet `Codable`; save serialization remains in
Sobu. Lot layouts have one format: the relationship section is optional, and
an omitted pair means neutral 50. Older readers ignore unknown fields rather
than rejecting the file.

### Sobu: Save and change the world

- [ ] `Codable` world state, validated when decoded.
- [ ] Restorable running actions.
- [ ] Session commands to place and remove items and add and remove Sims.
- [ ] Moving Sims between lots.

### Joban: Daily life

- [ ] A simulated day clock.
- [ ] Sleep as a Sim state, with wake rules.
- [ ] Posture changes from chairs, beds, and toilets.

## Critical path

Tokaido through Hokkaido had to happen in order, and did. Everything after
builds on the session and can proceed in parallel, with two exceptions:
Sobu's restorable actions should follow Yamanote's two-party action shape,
and Akita's storage work waits for its own measurements. The long pole is
Joban.

## Risks most likely to push estimates up

- Two-party actions are implemented with the actor as canonical owner; Sobu
  must preserve the target identity and reservation when actions become
  restorable.
- Saving mid-action requires a stable, versioned save format before games
  depend on it.
- The packed pack format may need a dependency, depending on the choice.
- Session performance is unmeasured; a slow step could force storage work
  earlier than planned.
- Content health is shared by every Sim, so a script that fails only in
  rare states could still be disabled for everyone.
- Hostile mod content is checked at known boundaries, but nothing fuzzes
  the lexer, parser, or decoders yet.

## Revision history

| Date | Change | Summary |
|---|---|---|
| 2026-12-17 | minor | The DocC references gained guides for both libraries, tutorials that build up one step at a time, full topic groups, and comments on every public enum case. The documentation workflow merges both references with `docc merge`; copying one over the other had broken links and navigation on core pages. No behavior changed. Estimates unchanged. |
| 2026-12-14 | minor | The NewbieHouse example is its own Swift package under `Examples/`, depending on the engine by path, and its entry point uses `swift-argument-parser` instead of hand-parsed arguments. The root package no longer builds the example: use `swift build --package-path Examples`, `swift test --package-path Examples`, and `swift run --package-path Examples NewbieHouse`. CI builds and tests the example package. Estimates unchanged. |
| 2026-12-14 | minor | XML content readers ignore unknown elements, attributes, and text so older engines can read newer content. Lot layouts return to one unversioned format; relationship pairs no longer require a version bump. The API remains pre-1.0, so format versions stay at 1. |
| 2026-12-14 | minor | Yamanote complete: NewbieHouse loads a standalone `swaf.xml`, keeps one goal state per Sim, raises directed friendships through explicit commands, reports friend and best-friend milestones, records targeted memories, and shows lifetime-goal completion, related-want scoring, and fear losses. Yamanote is 100% complete with no open estimate. |
| 2026-12-14 | minor | Yamanote core: added code-supplied Sim-targeted interactions, two-party reservations and routing, validated directed relationship state, relationship-scaled social effects, and optional lot relationship pairs. Missing pairs use neutral 50; the legacy per-Sim field stays ignored. The alpha socializing gate now passes. Yamanote is 80% complete with 8–16 hours estimated for the NewbieHouse SWAF demonstration. |
| 2026-12-14 | minor | SWAF entries now use one reward-point value for the aspiration meter and reward balance. Related wants tied to the selected lifetime want earn a 50% reward-point bonus; profiles may allow fear losses below zero. Nishi-Kyushu is 92% complete with 8–16 hours estimated for content-pack integration. |
| 2026-12-14 | minor | Targeted SWAF entries and memory-backed lifetime wants are implemented. Nishi-Kyushu is 83% complete with 8–16 hours estimated for content-pack integration; related-wish bonus scoring remains owner-deferred and unestimated. |
| 2026-12-14 | minor | Added DocC landing pages and tutorial collections for both library products, with compiled snippets and one dedicated credits section. Public comments use project terminology rather than repeated era and work-style comparisons. |
| 2026-12-14 | minor | Mod-facing pack, item, lot, and SWAF content now use XML. Added a workflow to build both DocC references; GitHub Pages deployment awaits enabling Pages for the repository. Estimates unchanged. |
| 2026-12-14 | minor | Robusta function calls now use explicit interpreter frames, so the 256-call recursion limit reports a typed error instead of exhausting the host stack. Added nested-call error-unwinding coverage. Estimates unchanged. |
| 2026-12-14 | minor | Contributor guidance now includes general design-process, cognitive-complexity, voice, and credits rules, plus verification levels and compatibility expectations. Added a Motive Engine-specific review guide. Estimates unchanged. |
| 2026-10-15 | minor | Schema `$id`s point to their files on GitHub raw instead of an unregistered domain. Schemas allow a `$schema` line, every NewbieHouse file references its schema, and a test enforces it. Estimates unchanged. |
| 2026-10-15 | minor | Lot layouts move into the core as `LotLayout`, a format with `schema/lot.json`, that builds a validated world and rejects or explicitly skips missing content. NewbieHouse uses it and is split into files; its output is unchanged. Estimates unchanged. |
| 2026-10-15 | minor | BUG-6 resolved by owner decision: the manifest's single `version` field is the pack format version. The display `version` string and the `format` field are gone. Estimates unchanged. |
| 2026-10-15 | minor | BUG-5 resolved by owner decision: enabling a pack that isn't disabled resets its interactions' history. Documented and covered by a test. Estimates unchanged. |
| 2026-10-14 | minor | BUG-4 fixed: the legacy item decoder rejects unknown motive names and entries that don't name exactly one motive, instead of skipping them. Estimates unchanged. |
| 2026-10-14 | minor | NewbieHouse runs on content packs: a base pack, a `newbie-extras` mod with a dependency, override, and script, an opt-in broken mod that shows script health, and extra pack folders from the command line. `lot.json` now only places items and Sims. Estimates unchanged. |
| 2026-10-14 | minor | Scorecard SCRIPT-4 and DOC-2 done: a test for Robusta's call-depth limit, and `schema/items.json` made self-contained with examples the decoder accepts and a test that decodes them. Estimates unchanged. |
| 2026-10-14 | minor | Renamed Chuo, Shikoku, and San'in to Yamanote, Sobu, and Joban: later milestones use regular JR lines once the Shinkansen routes run out. Estimates unchanged. |
| 2026-10-14 | major | Rewritten with an alpha gate (pre-alpha: socializing blocks), estimates, ranked work, and three new milestones (Chuo, Shikoku, San'in) from gaps found while assessing the gate. Earlier history is in git. |
