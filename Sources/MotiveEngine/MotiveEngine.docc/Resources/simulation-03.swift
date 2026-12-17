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
