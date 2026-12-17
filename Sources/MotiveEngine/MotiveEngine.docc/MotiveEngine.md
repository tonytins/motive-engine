# ``MotiveEngine``

Build needs-driven life simulations that run without a renderer.

## Overview

Motive Engine simulates Sims who get hungry, tired, and bored, and who choose
what to do about it. You describe the world and its content, step the
simulation, and receive typed events. How any of it looks is up to your game.

You work with three kinds of value:

- **Content** says what things can do: an ``ItemDefinition`` for a fridge, or a
  ``ContentPack`` full of them.
- **State** says how things are right now: a ``SimulationState`` with its Sims,
  households, and lots.
- **Results** say what happened: a ``SimulationStepResult`` with a snapshot and
  a list of events.

A ``SimulationSession`` holds the state and moves it forward:

@Snippet(path: "firstSimulation", slice: "loop")

Start with <doc:Adding-Motive-Engine>. If you'd rather learn step by step, the
tutorials begin at <doc:Tutorials>. Wants and fears come in a separate product,
`MotiveEngineSWAF`, and nothing here needs them.

> Important: Motive Engine is pre-1.0, so its API can still change.

## Topics

### Essentials

- <doc:Adding-Motive-Engine>
- <doc:Tutorials>
- <doc:Understanding-A-Step>
- ``SimulationSession``

### Simulation Results

- ``SimulationStepResult``
- ``SimulationSnapshot``
- ``SimulationEvent``
- ``SimulationPhase``
- ``SimulationPhasePlan``

### Player Commands

- ``SimulationCommand``
- ``SimulationSessionError``

### World State

- <doc:Saving-A-Game>
- ``SimulationState``
- ``SimStateData``
- ``SimPosture``
- ``HouseholdState``
- ``LotState``
- ``PlacedItem``
- ``GridPosition``
- ``GridSize``
- ``SimulationStateError``
- ``HouseholdStateError``
- ``LotStateError``

### Identifiers

- ``StringIdentifier``
- ``SimID``
- ``HouseholdID``
- ``LotID``
- ``ItemDefinitionID``
- ``ItemInstanceID``
- ``InteractionDefinitionID``

### Motives

- <doc:Motives-And-Free-Will>
- ``MotiveType``
- ``MotiveLevels``
- ``MotiveDecayRates``
- ``MotiveSignal``
- ``MotiveBenefit``
- ``MotiveSystem``
- ``MotiveLevelsError``

### Free Will

- ``AutonomyScoringSystem``
- ``AutonomyRanking``
- ``ScoredInteractionOffer``
- ``MotiveOpportunityContribution``
- ``AutonomyScoringError``

### Items and Interactions

- ``ItemDefinition``
- ``ItemIdentity``
- ``ItemModifier``
- ``ItemDefinitionCatalog``
- ``InteractionDefinition``
- ``InteractionRequirements``
- ``InteractionOffer``
- ``ItemDefinitionError``
- ``ItemDefinitionCatalogError``
- ``InteractionDefinitionError``

### Eligibility

- ``InteractionEligibilitySystem``
- ``InteractionEligibility``
- ``InteractionIneligibilityReason``
- ``InteractionActorSnapshot``
- ``InteractionItemSnapshot``
- ``InteractionSimSnapshot``
- ``InteractionItemSnapshotError``

### Actions and Routing

- ``InteractionActionSystem``
- ``InteractionActionState``
- ``InteractionActionStatus``
- ``InteractionActionInitiator``
- ``InteractionActionInterruptionReason``
- ``InteractionActionFailureReason``
- ``InteractionActionUpdate``
- ``InteractionActionError``
- ``InteractionRoutingSystem``
- ``InteractionRouteStep``

### Relationships

- <doc:Social-Interactions>
- ``SimRelationship``
- ``SimRelationshipError``

### Buffs

- <doc:Passive-Effects>
- ``BuffRule``
- ``BuffRuleSet``
- ``AmbientBuffRule``
- ``TimedBuff``
- ``BuffID``
- ``BuffContext``
- ``BuffEffect``
- ``BuffSystem``
- ``BuffEvaluation``
- ``BuffError``

### Content Packs

- <doc:Loading-Content-Packs>
- ``ContentPack``
- ``ContentPackManifest``
- ``ContentPackID``
- ``ContentSource``
- ``DirectoryContentSource``
- ``ContentComposer``
- ``ContentComposition``
- ``OverrideConflict``
- ``ContentPackError``

### Lot Layouts

- ``LotLayout``
- ``LotLayoutResult``
- ``MissingContentPolicy``
- ``LotLayoutError``

### Script Health

- ``ContentHealth``
- ``ScriptFailurePolicy``
- ``InteractionReference``
- ``PackDisableReason``
- ``ScriptFailurePolicyError``

### Interaction Scripts

- <doc:Scripting-Interactions>
- ``InteractionScript``
- ``InteractionScriptSystem``
- ``InteractionScriptInput``
- ``InteractionScriptResult``
- ``InteractionScriptFailure``
- ``InteractionScriptError``

### Running Robusta

- ``RobustaVM``
- ``RobustaCompiler``
- ``RobustaFrontend``
- ``Frontend``
- ``LexError``
- ``ParseError``
- ``ProgramError``
- ``RuntimeError``

### Robusta Syntax

- ``Lexer``
- ``Token``
- ``TokenKind``
- ``Keyword``
- ``Symbol``
- ``Statement``
- ``Expression``
- ``UnaryOperator``
- ``BinaryOperator``
- ``MatchPattern``
- ``Trilean``
- ``Instruction``
