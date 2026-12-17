# Motive Engine Documentation

I am designing the Motive Engine as an *extremely* modular framework around the idea of being easily unit testable and render-agnostic as possible. All the engine ever does is pass information back downstream to the frontend.

The core is needs-driven: Sims have motives that decay, and with free will they choose interactions that best satisfy their most urgent needs. Around that core sit independent pieces, each usable or skippable on its own:

- **Buffs** are passive effects on motives, such as ambient items or a temporary mood. They live in the core but do nothing unless a game adds rules or timed buffs.
- **Robusta** is a scripting language for item interactions. Scripts read a Sim's state through a typed boundary, and the simulation session runs them when an action starts to decide its motive effects.
- **Content packs** carry base content, expansions, and mods in one format: a manifest, item definitions, and scripts. Packs declare dependencies, and their IDs are namespaced so mods can only replace content they deliberately override.
- **Wants and fears (SWAF)** ship as a separate, optional `MotiveEngineSWAF`
  product. It supports want-and-fear boards, wish-style promises, and per-Sim
  memories of game-reported events; a basic game can leave it out entirely.

In theory, it should be possible run this from the terminal using nothing but an ASCII interface and emojis.

## Start here

The API references are built by CI. Enable GitHub Pages for Actions deployment
before the published links will resolve.

- [MotiveEngine API reference](https://tonytins.github.io/motive-engine/documentation/motiveengine/)
  — generated from the public core API.
- [MotiveEngineSWAF API reference](https://tonytins.github.io/motive-engine/documentation/motiveengineswaf/)
  — generated from the optional wants-and-fears product.
- [Roadmap](./ROADMAP.md) — the alpha gate, milestones, estimates, and
  what comes next.
- [Architecture overview](./architecture.md) — current foundations and
  the proposed data-oriented direction.
- [Modding guide](./modding.md) — building content packs: manifests,
  items, scripts, and overrides.
- [Contributor guide](./contributing.md) — build, test, and contribution
  expectations.
- [Engineering scorecard](./scorecard.md) — performance budgets and verified
  status for every area, with the tests that prove it.

## Guides for game developers

The API references include guides and tutorials for adding the package to a
game, running a simulation, motives and free will, social interactions, buffs,
content packs, scripts, saving, and wants and fears. Their source is in each
library's `.docc` folder. To read them locally, run:

```sh
swift package --disable-sandbox preview-documentation --target MotiveEngine
```

Authoring items, interactions, and scripted behavior is covered by the
[modding guide](./modding.md).

A guide to testing game content is still to be written.

These guides should document supported, implemented behavior. Proposed
features should be labeled as such rather than presented as usable APIs.

## Source and API references

Use the source code and its comments for precise API details. This guide
is the higher-level explanation of concepts, boundaries, and intended
usage. Public documentation should stay aligned with the implementation
as these APIs evolve.

## Credits

Motive Engine draws conceptual inspiration from needs-driven life simulation
and from the scripting conventions of Linden Scripting Language. The engine
implements those ideas independently and its APIs, data formats, and content
language are defined by this project.
