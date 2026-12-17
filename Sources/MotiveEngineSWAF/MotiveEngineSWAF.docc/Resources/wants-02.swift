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
