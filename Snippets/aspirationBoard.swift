// snippet.hide
import MotiveEngine
import MotiveEngineSWAF

struct InvalidIdentifier: Error {
    let text: String
}

func identifier<ID: StringIdentifier>(_ text: String) throws -> ID {
    guard let id = ID(text) else {
        throw InvalidIdentifier(text: text)
    }
    return id
}

let bobID: SimID = try identifier("bob")
let motives = try MotiveLevels(levels: [
    .hunger: 45, .energy: 70, .hygiene: 80,
    .bladder: 60, .social: 55, .fun: 20,
])
let world = try SimulationState(
    sims: [SimStateData(id: bobID, motives: motives, posture: .standing)],
    households: [],
    lots: []
)
let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30, .energy: 0.15, .hygiene: 0.20,
    .bladder: 0.35, .social: 0.10, .fun: 0.25,
])

var session = try SimulationSession(
    state: world,
    itemCatalog: try ItemDefinitionCatalog(definitions: []),
    motiveDecayRates: decayRates
)
// snippet.show

// snippet.catalog
let catalog = try WantFearCatalog(definitions: [
    try WantFearDefinition(
        id: try identifier("watch-tv"),
        kind: .want,
        name: "Watch some TV",
        trigger: .interactionCompleted(
            itemDefinitionID: try identifier("television"),
            interactionDefinitionID: nil
        ),
        motiveWeights: [.fun: 4],
        rewardPoints: 10
    ),
    try WantFearDefinition(
        id: try identifier("get-promoted"),
        kind: .want,
        name: "Get promoted",
        trigger: .gameEvent(try identifier("promoted")),
        requiredTags: [try identifier("stage:adult")],
        rewardPoints: 40
    ),
    try WantFearDefinition(
        id: try identifier("go-hungry"),
        kind: .fear,
        name: "Go hungry",
        trigger: .motiveBelow(.hunger, level: 10),
        rewardPoints: 15
    ),
])
// snippet.end

// snippet.state
let profile = try AspirationProfile(
    tags: [try identifier("stage:adult")],
    wantSlots: 2,
    fearSlots: 1,
    fulfillmentBuff: try TimedBuff(
        id: try identifier("fulfilled"),
        signals: [MotiveSignal(motiveType: .fun, strengthPerSecond: 0.5)],
        durationSeconds: 30
    )
)
var aspiration = try AspirationState(simID: bobID, profile: profile, seed: 1)
aspiration = try AspirationSystem.reroll(
    aspiration,
    catalog: catalog,
    motives: motives
).state
// snippet.end

// snippet.observe
var commands: [SimulationCommand] = []

for _ in 1...60 {
    let step = try session.step(bySeconds: 1, commands: commands)
    commands = []

    guard let sim = session.state.sim(for: bobID) else {
        break
    }
    let update = try AspirationSystem.observe(
        aspiration,
        events: step.events,
        catalog: catalog,
        motives: sim.motives
    )
    aspiration = update.state
    commands += update.commands
}
// snippet.end

// snippet.report
let promotion = try AspirationSystem.report(
    try identifier("promoted"),
    to: aspiration,
    catalog: catalog,
    motives: motives
)
aspiration = promotion.state
commands += promotion.commands

for event in promotion.events {
    switch event {
    case .wantFulfilled(_, let id, _, let points):
        print("Fulfilled \(id.rawValue) for \(points) points")
    case .fearRealized(_, let id, _, let points):
        print("Realized \(id.rawValue): \(points) points")
    case .boardRerolled, .offerExpired:
        break
    }
}
// snippet.end

// snippet.wishes
let wishProfile = try AspirationProfile(
    wantSlots: 4,
    fearSlots: 0,
    lockLimit: 2,
    tracksAspiration: false,
    requiresPromise: true,
    offerLifetimeSeconds: 600
)
var wishes = try AspirationState(simID: bobID, profile: wishProfile, seed: 2)
wishes = try AspirationSystem.reroll(wishes, catalog: catalog, motives: motives).state

if let offer = wishes.wants.first {
    wishes = try AspirationSystem.lock(offer.definitionID, in: wishes)
}
wishes = try AspirationSystem.advance(wishes, bySeconds: 1).state
// snippet.end
