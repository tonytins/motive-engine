# Review Guide

Use this checklist when reviewing a change to Motive Engine. The rules it
checks against are in [AGENTS.md](AGENTS.md).

## Before reviewing

- Read the change description and the relevant code, tests, roadmap entry,
  scorecard row, and docs.
- Identify what behavior should now work through the public API or example.
- Check the available build, test, benchmark, and CI results.
- Run `swift build` and `swift test` when the change or its verification
  warrants it.
- Run `swift run --package-path Examples NewbieHouse` for session, event, buff,
  or content-loading behavior.
- Run `swift run -c release MotiveEngineBenchmarks` for a benchmarked or hot
  path. Report checks that could not run; do not report them as verified.

## Review checklist

- Does the behavior match the stated intent, including invalid, empty,
  missing, over-large, and non-finite input?
- **Stability:** Can anything in the change crash library code or hang on
  hostile content? Does every failure produce a typed error instead of a
  trap or silent fallback?
- **Boundaries:** Are file paths, IDs, values, indices, sizes, arithmetic,
  and caller input validated before use? Can a pack read outside its own
  folder or follow a link outside it?
- **Determinism:** Does the same input produce the same result? Are entities
  processed by stable ID, ties broken by stable ID, and random work driven
  from a stored seed rather than the clock or system randomness?
- **State preservation:** Does a throwing step leave the session unchanged?
  Is state built locally and committed only after success?
- **Scripts:** Do scripts stay inside instruction, call-depth, and recursion
  limits? Does a script failure affect only its action and feed script health
  instead of stopping the step?
- **Optional extensions:** Do absent buffs, scripts, packs, and SWAF leave
  core behavior unchanged? Does core code remain independent of SWAF?
- **Public API:** Are public declarations documented? Is a public enum change,
  breaking API, target or product change, or result change called out?
- **Forward compatibility:** Can older packs and saved state remain readable
  after a format change? Are new fields optional or independently guarded
  when possible? Does an incompatible format deliberately raise a version
  boundary?
- **Content contracts:** Do pack, item, lot, and SWAF changes update the
  schema, example, decoder, modding guide, and schema-decoding test together?
- **Concept boundaries:** Are definitions separate from instances,
  eligibility separate from scoring and execution, and advertised benefits
  separate from applied effects?
- **Tests:** Does each changed behavior have a focused test? Does each new
  failure case trigger the failure and prove the report and state behavior?
  Would the test fail if the change were removed or deliberately broken?
- **Benchmarks:** Is a storage or hot-path change justified by a before-and
  after measurement? Are budget changes and workload regressions called out?
- **Docs:** Are the roadmap, scorecard, architecture, modding guide, schemas,
  and public comments accurate after the change? Do they describe only what
  works today?

## Writing review comments

- Report concrete correctness, stability, determinism, compatibility,
  reliability, or missing-test concerns. Don't block on personal style
  preferences.
- Point to the smallest relevant location, explain its impact, and give a
  useful next step.
- Prioritize findings by impact:
  - **Blocking:** stops the package from building or the engine from running,
    crashes on reachable input, corrupts state, or loses mod or save data.
  - **High:** breaks a common public workflow, a save or pack format, or
    deterministic behavior.
  - **Medium:** causes a limited but meaningful behavior or reliability
    issue, or leaves docs describing something that isn't true.
  - **Low:** a small edge case or non-blocking improvement.
- If no actionable issues remain, say so and list important checks that were
  not run.

## Credits

This guide follows the review practices used across Osmium, Nuvo, and
CityLimits, while checking the rules specific to Motive Engine.
