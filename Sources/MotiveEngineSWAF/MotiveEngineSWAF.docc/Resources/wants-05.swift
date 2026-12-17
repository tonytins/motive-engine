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
let profile = try AspirationProfile(
    tags: [try identifier("stage:adult")],
    wantSlots: 2,
    fearSlots: 1
)
var aspiration = try AspirationState(simID: bobID, profile: profile, seed: 1)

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

let motives = try MotiveLevels(levels: [
    .hunger: 45, .energy: 70, .hygiene: 80,
    .bladder: 60, .social: 55, .fun: 20,
])
aspiration = try AspirationSystem.reroll(
    aspiration,
    catalog: catalog,
    motives: motives
).state

for slot in aspiration.wants + aspiration.fears {
    if let definition = catalog.definition(for: slot.definitionID) {
        print("\(definition.kind): \(definition.name)")
    }
}

func advance(
    _ session: inout SimulationSession,
    scoring aspiration: inout AspirationState,
    with commands: [SimulationCommand]
) throws -> [SimulationCommand] {
    let step = try session.step(bySeconds: 1, commands: commands)
    guard let sim = session.state.sim(for: aspiration.simID) else {
        return []
    }
    let update = try AspirationSystem.observe(
        aspiration,
        events: step.events,
        catalog: catalog,
        motives: sim.motives
    )
    aspiration = update.state
    return update.commands
}

let promotion = try AspirationSystem.report(
    try identifier("promoted"),
    to: aspiration,
    catalog: catalog,
    motives: motives
)
aspiration = promotion.state
print("Reward points: \(aspiration.rewardPoints)")
