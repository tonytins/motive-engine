# AGENTS.md: guide for AI agents and contributors

Motive Engine is a reusable, render-agnostic engine for needs-driven life
simulations in the style of The Sims, written in **Swift only** (Swift 6.3,
language mode 6) as a Swift package for macOS and Linux. The library targets
have **no external dependencies**; don't add one without the owner's approval.
The example is a separate package that uses `swift-argument-parser` for its
command line. Write the name as **Motive Engine** in prose and docs; the
modules and products are `MotiveEngine` and `MotiveEngineSWAF`. The goal is
one engine that games from Sims 1-style to Sims 3-style can build on, with
content that modders can extend safely. The engine reports what happens;
games decide how to show it. Read this file first, then `docs/`.

**The API is still subject to change.** Motive Engine is pre-1.0, so keep
format versions at 1 and make changes forward-compatible instead of raising a
version for every change.

## 1. Orientation (5 minutes)

| Read | Why |
|---|---|
| [docs/architecture.md](./docs/architecture.md) | How the systems work and fit together: motives, items, free will, actions, the session, buffs, scripts, content packs, script health, SWAF |
| [docs/ROADMAP.md](./docs/ROADMAP.md) | Stage and alpha gate, **current focus**, milestones with estimates, ranked work, risks |
| [docs/scorecard.md](./docs/scorecard.md) | Performance budgets and measurements, per-area status with the evidence for every row, known issues |
| [docs/contributing.md](./docs/contributing.md) | Setup, project layout, principles, tests, docs, pull requests |
| [docs/modding.md](./docs/modding.md) | The content-pack format as modders see it; keep it true when formats change |
| [Sources/MotiveEngine/VM/README.md](./Sources/MotiveEngine/VM/README.md) | The Robusta language and its host boundary |
| [.agents/skills/swift-guidelines/SKILL.md](./.agents/skills/swift-guidelines/SKILL.md) | Swift style: naming, documentation, control flow, extensions, tests |
| `schema/` | Content schemas and examples decoded by tests |
| [REVIEW.md](./REVIEW.md) | Checks to make when reviewing a change |

Read the guide for the work at hand rather than every project document:

| Working on | Read |
|---|---|
| Finding a subsystem or understanding architecture | [docs/architecture.md](./docs/architecture.md), then [REVIEW.md](./REVIEW.md) |
| Building or verifying a change | [docs/contributing.md](./docs/contributing.md), then [REVIEW.md](./REVIEW.md) |
| Packs, schemas, mods, or script content | [docs/modding.md](./docs/modding.md), `schema/`, and [REVIEW.md](./REVIEW.md) |
| Robusta or script integration | [Sources/MotiveEngine/VM/README.md](./Sources/MotiveEngine/VM/README.md), then [REVIEW.md](./REVIEW.md) |
| Roadmap, release, or documentation status | [docs/ROADMAP.md](./docs/ROADMAP.md) and [docs/scorecard.md](./docs/scorecard.md) |

## 2. Workspace map

```text
Sources/
  MotiveEngine/              the core library
    Motives Items Interactions Autonomy Actions
                             needs, content, eligibility, free will, action execution
    World Lot SimulationSession SimulationPhases SimulationResults
                             validated world state, routing, the step loop, events
    Buffs                    rule-based and timed passive effects
    InteractionScripts       the typed boundary between Robusta and interactions
    Content/                 content packs, composition, script health
    VM/                      Robusta: lexer, parser, IR, runtime
  MotiveEngineSWAF/          optional wants and fears
Tests/
  MotiveEngineTests/         core suites (Swift Testing)
  MotiveEngineSWAFTests/     SWAF suites
Examples/                    a separate package, built with `--package-path Examples`
  Package.swift              depends on the engine at the repository root
  NewbieHouse/               runnable example: two Sims on a lot from lot.xml
  Tests/NewbieHouseTests/    command-line parsing tests
Snippets/                    compiled code shown in the DocC guides
Benchmarks/                  performance budgets (see the scorecard)
schema/                      content-file schemas
docs/                        architecture, roadmap, scorecard, guides
Stash/                       reference material only; never an implementation contract
```

**Boundaries are enforced by targets and by convention.**
- `MotiveEngineSWAF` is a separate target that depends only on the public API
  of `MotiveEngine`, so the compiler enforces that boundary. Never make core
  code depend on SWAF, and never widen core access just for SWAF.
- `VM/` knows nothing about the simulation: no motives, items, Sims, or
  sessions. Engine integration belongs in `InteractionScripts.swift` and the
  session, not in the VM.
- File access is confined to `DirectoryContentSource`. Everything else works
  on values or on the `ContentSource` protocol.

## 3. Golden rules

### Design Process

- **Iterate.** A first design or name is a draft. Rebuild clumsy parts as
  understanding improves.
- **Ask when a decision is open.** Explain the reasoning behind a suggestion.
  A request that starts a discussion, such as "discuss" or "brainstorm",
  gets a conversation, not implementation.
- **Do one thing.** Give each program, function, type, command, or interface
  one clear purpose. Split separate jobs instead of growing an existing one
  with unrelated options.
- **Make the pieces work together.** Prefer clear boundaries, simple inputs
  and outputs, and composition over monolithic machinery.
- **Start small and try it.** Build a prototype early. Reuse plain formats
  and established mechanisms; rebuild clumsy parts when understanding
  improves.
- **Keep it simple.** Prefer the shape with fewer parts, assumptions, and
  special cases when approaches meet the same need. Don't mistake less code
  for simplicity. Keep complexity when a real requirement needs it.
- **Say what is uncertain.** Distinguish assumptions, unverified behavior,
  and behavior that still needs testing.

### Reduce Cognitive Complexity

- Write code so a reader can understand behavior without carrying excessive
  detail in mind.
- Keep control flow flat, state transitions visible, and data ownership
  obvious.
- Avoid unnecessary nesting, hidden control flow, and abstractions that
  force readers to reconstruct what happens.
- Keep necessary complexity visible instead of disguising it behind short,
  compressed logic or indirection.

### Voice

Trust the reader. Lead with the outcome or decision, explain only what
matters, and stop.

- State what happened. Don't add padding or repeat the request.
- Give a remedy only when it isn't obvious and the reader needs it.
- Explain uncertainty and tradeoffs when they affect a decision.
- Keep questions for decisions the reader must make.
- Don't make software or an agent talk about itself.

### Credits

Document software in Motive Engine's own terms. Describe what a system does
and why it exists without repeatedly naming works that inspired it.

- If another work meaningfully inspired Motive Engine, give it credit once
  in a dedicated `Credits` section or changelog.
- Credit directly derived code beside the implementation.
- Keep comparisons or adaptations separate when they explain a concrete
  relationship or edge case.

### Never crash (outranks feature work)

Games build on the engine and players load mods into it. Malformed content,
a bad command, a broken script, or an odd save must produce an error the
game can act on, never a trap. Don't ship a feature by adding a crash path;
fix a crash before building on top of it.

- **Library code never traps.** No force unwraps (`!`), `try!`, `as!`,
  implicitly unwrapped optionals, `fatalError`, `precondition`,
  `preconditionFailure`, or `assert`-based control flow in `Sources/`.
  Throw a typed error and propagate it with `try`; use `guard let … else
  { throw … }`. Unfinished features throw rather than trap.
- **No silent fallbacks for bad content.** A default is fine when the input
  is valid and the default is the documented meaning. Invalid content is
  reported, never quietly replaced.
- **Input-derived numbers are hostile.** Check `isFinite` for every `Double`
  that comes from content, callers, or arithmetic on them. Guard division by
  zero. Use `addingReportingOverflow` or clamp for counts that can grow.
  Check indices with `indices.contains` before subscripting.
- **Bound loops and recursion** that content can drive. Robusta has an
  instruction limit and a call-depth limit; new interpreters, graph walks,
  and searches need their own bounds or seen-sets.
- **Failures change nothing.** A throwing `step` leaves the session as it
  was. Build the next state in locals and commit it only at the end.
- **Contain content failures.** A failing script fails one action and feeds
  script health; it never stops a step. Follow that pattern for any new
  content-driven behavior.
- **Prove it.** Every crash or bad-input fix comes with a small regression
  test that failed before the fix.
- **Checked by hand for now.** Until a lint runs in CI (scorecard REL-6),
  run the search in [section 5](#5-before-you-finish-a-task) before
  finishing.

### Engine rules

1. **Render-agnostic.** No UI, rendering, logging, or printing in the
   libraries. Report what happened through typed events and results.
2. **Deterministic.** The same inputs always give the same results. Process
   entities in stable-ID order, break ties by stable IDs, take randomness
   only from a stored seed, and never read the clock. Cooldowns and timers
   count down by a step's elapsed time.
3. **Values, not objects.** Model state as `Sendable` structs and enums,
   and logic as pure systems (`MotiveSystem`, `BuffSystem`,
   `AspirationSystem`). `SimulationSession` is the only coordinator, and it
   doesn't own concurrency.
4. **Keep concepts separate.** Reusable definitions apart from instance
   state; eligibility, scoring, and execution as separate steps; advertised
   benefits apart from applied effects.
5. **Optional stays optional.** Buffs, scripts, content packs, and SWAF must
   never be required for a basic simulation, and their absence must leave
   behavior unchanged (see `OptionalExtensionTests.swift`).
6. **Every stable ID is a `StringIdentifier`.** New ID types conform to it
   instead of repeating validation and coding.
7. **Tests are the gate.** Swift Testing (`import Testing`, `@Test`), never
   XCTest. Test through the public API where possible, keep tests
   deterministic, and use `@Test(arguments:)` for shared checks.
8. **Public API is documented, and breaking changes are said out loud.**
   Every public declaration gets a documentation comment. A new case in a
   public enum, such as `SimulationEvent`, `SimulationCommand`, or a failure
   reason, breaks exhaustive `switch`es in games: update NewbieHouse and
   call it out in the change.
9. **Follow the [Swift guidelines](./.agents/skills/swift-guidelines/SKILL.md)**,
   and match the surrounding code when they disagree.
10. **Measure before optimizing.** Benchmark first, and record measurements
    separately from budgets.
11. **Test failure behavior.** A focused test must trigger a new failure and
   prove the typed error, state preservation, and intended recovery.
   Deliberately break the implementation before restoring it to prove a
   test fails without the change.
12. **Preserve compatibility.** A change to saves, packs, schemas, protocols,
   or public APIs must keep old readers safe where possible. Prefer an
   optional field or other forward-compatible change. If old readers cannot
   safely read the format, raise a format version deliberately and describe
   the boundary.

### Checking Examples

If DistroBox, Docker, or Apple Container are available, run examples or throw 
away tools inside a small container on an unused display and keep the desktop
untouched. If no container runtime is available, stop and say so instead 
of drawing on the desktop.

## 4. Picking work

Priorities: whatever blocks the next stage first, then small items that
close scorecard rows, then the long tail.

0. **Read [docs/ROADMAP.md](./docs/ROADMAP.md):** the alpha gate, **Current
   focus**, and the ranked work. Unchecked items are plans, not available
   behavior. Scope decisions marked for the owner are not yours to make; ask.
1. **Check [docs/scorecard.md](./docs/scorecard.md):** each area's `missing`
   and `partial` rows, performance scenarios that are not benchmarked yet,
   and open known issues. Its statuses are verified; prefer them to
   estimates.
2. **Small, self-contained fixes** from the scorecard are good warm-ups: a
   missing regression test, a broken schema reference.

## 5. Before you finish a task

```sh
swift build                                     # every target: libraries, tests, benchmarks
swift test                                      # all suites
swift build --package-path Examples             # the example package
swift test --package-path Examples              # the example's tests
swift run --package-path Examples NewbieHouse   # if you touched the session, events, buffs, or content loading
swift run -c release MotiveEngineBenchmarks     # if you touched a benchmarked or hot path
grep -rnE 'try!|as!|fatalError|precondition|preconditionFailure' Sources   # must print nothing
```

Report verification separately. Passing build or test commands do not prove
runtime behavior:

- Build and test results show that commands completed.
- A NewbieHouse run shows that the example started and completed the checked
  action.
- A benchmark result shows the measured workload on the checked host.
- A release archive or platform check is not verified unless it was run.
- An unchecked desktop, platform, mod, or interaction must be reported as
  unchecked.

Then bring the docs up to date in the same change:

- [docs/ROADMAP.md](./docs/ROADMAP.md): tick the checklist item, update the
  milestone row's done percentage and estimate, bump the status line, and
  add a revision-history row.
- [docs/scorecard.md](./docs/scorecard.md): flip the rows you moved, with
  their new evidence, and update the summary counts.
- [docs/architecture.md](./docs/architecture.md) for behavior, and
  [docs/modding.md](./docs/modding.md) plus `schema/` for anything content
  authors can see.

Describe only what works today. Sessions can end abruptly, so keep the tree
building and the tests green at every step; the roadmap's revision history
and the git log are how the next session picks up.

## 6. Parallel agents

- Use your own build directory to avoid SwiftPM's lock:
  `swift build --scratch-path .build/agent-<name>`, and the same flag for
  `swift test` and `swift run`. Delete it when you finish.
- Edit only the files you own. Shared files get small, surgical edits:
  `SimulationSession.swift`, `SimulationResults.swift`, `Package.swift`,
  `docs/ROADMAP.md`, and `docs/scorecard.md`. Re-read before editing.
- Put new systems in new files rather than growing a shared one.
- If someone else's in-progress edit breaks the build, wait and retry; don't
  fix their files.
- Keep `Package.swift` valid at all times; one broken manifest breaks
  everyone's build.

## 7. Where things are tracked

- [docs/ROADMAP.md](./docs/ROADMAP.md): stage, current focus, milestones,
  ranked work, and revision history.
- [docs/scorecard.md](./docs/scorecard.md): performance budgets and
  measurements, per-area status with evidence, and known issues.
- [docs/architecture.md](./docs/architecture.md): how the systems work.
- [docs/modding.md](./docs/modding.md) and `schema/`: the content formats.
- `Sources/` and `Tests/`: executable behavior and its regression tests.
- Git history: what changed and why.

Use issues and pull requests for discussion. Keep durable status in the
roadmap and scorecard, not in chat.

## 8. Keeping content formats complete

Content files are a public contract with modders.

- When the item decoder gains a field (`ItemContentFile.swift`), add it to
  `schema/pack-items.xsd`, its example, and [docs/modding.md](./docs/modding.md)
  in the same change. The same goes for `pack.xml`, `lot.xml`, and `swaf.xml`.
- Optional new fields keep existing packs loading. A change that existing
  packs can't load is a new pack format `version`: raise
  `ContentPackManifest.supportedVersions` deliberately and say so.
- Every schema example must be decoded by a test.
- Content errors name the file at fault (`ContentPackError.invalidFile`), and
  no pack may read outside its own folder.

## 9. Calling things out

The owner often reviews changes alone, so make review easy. Put these in
the summary and the commit message:

- **Changes that break games or packs.** Public API changes, including a
  new case in a public enum ([engine rule 8](#engine-rules)); a new pack
  format `version` or schema change ([section 8](#8-keeping-content-formats-complete));
  and anything that changes results for the same inputs, since games and
  tests rely on [determinism](#engine-rules).
- **Shared-surface changes.** New or renamed targets or products in
  `Package.swift`, and benchmark budget changes or a workload that got
  slower. New dependencies need the owner's approval first; don't just
  mention them afterward.
- **Judgment calls**, such as a scope decision, a default, or a trade-off
  you picked between two reasonable options.
- **Anything you couldn't verify.** Name each [section 5](#5-before-you-finish-a-task)
  check you skipped and why, and report warnings or flaky tests, e.g.
  "builds with two new warnings; benchmarks not run".
- **Risks outside your task.** Report them; don't fix them quietly in an
  unrelated change. If one is confirmed, add it to the scorecard's known
  issues so it outlives the session.

## 10. Personal Configuration

Keep personal preferences and machine-specific guidance in git-ignored
`*.local` files or directories, such as `AGENTS.local.md`, rather than in
shared project instructions. Check for relevant local guidance before
environment-specific work.
