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

let fridgeDefinitionID: ItemDefinitionID = try identifier("fridge")
let eatID: InteractionDefinitionID = try identifier("eat")

let fridge = try ItemDefinition(
    id: fridgeDefinitionID,
    identity: ItemIdentity(name: "Fridge", itemTypes: .appliance),
    signals: [],
    interactions: [
        try InteractionDefinition(
            id: eatID,
            name: "Have a Snack",
            advertisedBenefits: [MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: 2)],
            motiveEffects: [MotiveSignal(motiveType: .hunger, strengthPerSecond: 2)],
            durationSeconds: 20
        )
    ]
)
let catalog = try ItemDefinitionCatalog(definitions: [fridge])

let lotID: LotID = try identifier("home")
let kitchenFridgeID: ItemInstanceID = try identifier("kitchen-fridge")

let lot = try LotState(
    id: lotID,
    bounds: GridSize(width: 6, height: 6),
    placedItems: [
        PlacedItem(
            id: kitchenFridgeID,
            definitionID: fridgeDefinitionID,
            position: GridPosition(x: 4, y: 3)
        )
    ]
)

let bobID: SimID = try identifier("bob")

let bob = SimStateData(
    id: bobID,
    motives: try MotiveLevels(levels: [
        .hunger: 25, .energy: 70, .hygiene: 80,
        .bladder: 60, .social: 55, .fun: 40,
    ]),
    posture: .standing,
    currentLotID: lotID,
    position: GridPosition(x: 0, y: 3)
)
let world = try SimulationState(sims: [bob], households: [], lots: [lot])

let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30, .energy: 0.15, .hygiene: 0.20,
    .bladder: 0.35, .social: 0.10, .fun: 0.25,
])
var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates
)

func describe(_ event: SimulationEvent) -> String? {
    switch event {
    case .positionChanged(let simID, _, let position):
        "\(simID.rawValue) walks to \(position.x), \(position.y)"
    case .actionChanged(let simID, let action) where action.status == .completed:
        "\(simID.rawValue) finished: \(action.offer.name)"
    case .actionChanged(let simID, let action) where action.status == .interrupted(.cancelled):
        "\(simID.rawValue) gave up on: \(action.offer.name)"
    default:
        nil
    }
}

for _ in 1...30 {
    let result = try session.step(bySeconds: 1)

    for line in result.events.compactMap(describe) {
        print(line)
    }
}

let command = SimulationCommand.startInteraction(
    simID: bobID,
    itemInstanceID: kitchenFridgeID,
    interactionDefinitionID: eatID
)
do {
    let requested = try session.step(bySeconds: 1, commands: [command])
    print(requested.events.compactMap(describe))
} catch SimulationSessionError.simAlreadyInteracting(let simID) {
    print("\(simID.rawValue) is busy")
} catch SimulationSessionError.interactionUnreachable(let simID, _) {
    print("\(simID.rawValue) can't get there")
}
