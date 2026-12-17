// snippet.hide
import MotiveEngine
// snippet.show

// snippet.identifiers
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
let lotID: LotID = try identifier("home")
let fridgeDefinitionID: ItemDefinitionID = try identifier("fridge")
let kitchenFridgeID: ItemInstanceID = try identifier("kitchen-fridge")
let eatID: InteractionDefinitionID = try identifier("eat")
// snippet.end

// snippet.content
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
// snippet.end

// snippet.world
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
let world = try SimulationState(sims: [bob], households: [], lots: [lot])
// snippet.end

// snippet.session
let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30, .energy: 0.15, .hygiene: 0.20,
    .bladder: 0.35, .social: 0.10, .fun: 0.25,
])

var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates
)
// snippet.end

// snippet.loop
for _ in 1...30 {
    let result = try session.step(bySeconds: 1)

    for event in result.events {
        switch event {
        case .positionChanged(let simID, _, let position):
            print("\(simID.rawValue) walks to \(position.x), \(position.y)")
        case .actionChanged(let simID, let action) where action.status == .completed:
            print("\(simID.rawValue) finished: \(action.offer.name)")
        default:
            break
        }
    }
}
// snippet.end
