// snippet.hide
import MotiveEngine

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
let bettyID: SimID = try identifier("betty")
let lotID: LotID = try identifier("home")
let tvDefinitionID: ItemDefinitionID = try identifier("television")
let tvID: ItemInstanceID = try identifier("living-room-tv")
let watchID: InteractionDefinitionID = try identifier("watch")
let comfortable = try MotiveLevels(
    levels: Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 70.0) })
)
let tv = try ItemDefinition(
    id: tvDefinitionID,
    identity: ItemIdentity(name: "Television", itemTypes: .recreation),
    signals: [],
    interactions: [
        try InteractionDefinition(
            id: watchID,
            name: "Watch TV",
            advertisedBenefits: [MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 1)],
            motiveEffects: [MotiveSignal(motiveType: .fun, strengthPerSecond: 1)],
            durationSeconds: 20
        )
    ]
)
let catalog = try ItemDefinitionCatalog(definitions: [tv])
let world = try SimulationState(
    sims: [
        SimStateData(
            id: bobID, motives: comfortable, posture: .standing,
            currentLotID: lotID, position: GridPosition(x: 0, y: 0)),
        SimStateData(
            id: bettyID, motives: comfortable, posture: .standing,
            currentLotID: lotID, position: GridPosition(x: 3, y: 0)),
    ],
    households: [],
    lots: [
        try LotState(
            id: lotID,
            bounds: GridSize(width: 6, height: 6),
            placedItems: [
                PlacedItem(id: tvID, definitionID: tvDefinitionID, position: GridPosition(x: 2, y: 4))
            ])
    ]
)
let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30, .energy: 0.15, .hygiene: 0.20,
    .bladder: 0.35, .social: 0.10, .fun: 0.25,
])
// snippet.show

// snippet.definition
let chatID: InteractionDefinitionID = try identifier("chat")
let chat = try ItemDefinition(
    id: try identifier("social:chat"),
    identity: ItemIdentity(name: "Chat", itemTypes: .sim),
    signals: [],
    interactions: [
        try InteractionDefinition(
            id: chatID,
            name: "Chat",
            advertisedBenefits: [MotiveBenefit(motiveType: .social, expectedStrengthPerSecond: 3)],
            motiveEffects: [MotiveSignal(motiveType: .social, strengthPerSecond: 3)],
            durationSeconds: 10
        )
    ]
)

var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates,
    simInteractionDefinitions: [chat]
)
// snippet.end

// snippet.start
var commands: [SimulationCommand] = [
    .startSimInteraction(
        simID: bobID,
        targetSimID: bettyID,
        interactionDefinitionID: chatID
    )
]
// snippet.end

// snippet.friendship
for _ in 1...15 {
    let result = try session.step(bySeconds: 1, commands: commands)
    commands = []

    for case .actionChanged(let simID, let action) in result.events {
        guard action.status == .completed, let targetID = action.offer.targetSimID else {
            continue
        }
        let current = session.state.relationship(from: simID, to: targetID) ?? 50
        let raised = try SimRelationship(from: simID, to: targetID, value: min(100, current + 10))
        commands.append(.setRelationship(raised))
    }
}
// snippet.end
print(session.state.relationships)
