import MotiveEngine

let world = try SimulationState(
    sims: [],
    households: [],
    lots: []
)
let catalog = try ItemDefinitionCatalog(definitions: [])
let decayRates = try MotiveDecayRates(
    ratesPerSecond: Dictionary(uniqueKeysWithValues:
        MotiveType.allCases.map { ($0, 0.01) }
    )
)

var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates
)

let step = try session.step(bySeconds: 1, commands: [])
let snapshot = step.snapshot
let events = step.events
