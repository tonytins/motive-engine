// snippet.hide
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
// snippet.show

// snippet.session
var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates
)
// snippet.end

// snippet.step
let step = try session.step(
    bySeconds: 1,
    commands: []
)
// snippet.end

// snippet.results
let snapshot = step.snapshot
let events = step.events
// snippet.end
