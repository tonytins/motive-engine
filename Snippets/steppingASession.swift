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

var session = try SimulationSession(
    state: world, itemCatalog: catalog, motiveDecayRates: decayRates)
// snippet.show

// snippet.command
let result = try session.step(
    bySeconds: 1,
    commands: [
        .startInteraction(
            simID: bobID,
            itemInstanceID: tvID,
            interactionDefinitionID: watchID
        )
    ]
)
// snippet.end

// snippet.rejected
do {
    try session.step(bySeconds: 1, commands: [.cancelInteraction(simID: bettyID)])
} catch SimulationSessionError.noActiveInteraction(let simID) {
    print("\(simID.rawValue) isn't doing anything to cancel")
}
// snippet.end

// snippet.actions
for case .actionChanged(let simID, let action) in result.events {
    switch action.status {
    case .running:
        let progress = action.elapsedSeconds / action.offer.durationSeconds
        print("\(simID.rawValue) is busy with \(action.offer.name): \(progress)")
    case .completed:
        print("\(simID.rawValue) finished \(action.offer.name)")
    case .interrupted(let reason):
        print("\(simID.rawValue) stopped: \(reason)")
    case .failed(let reason):
        print("\(simID.rawValue) couldn't continue: \(reason)")
    }
}
// snippet.end
