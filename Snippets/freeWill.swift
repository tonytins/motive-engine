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

func offers(
    item: String, advertises benefits: [MotiveBenefit]
) throws -> [InteractionOffer] {
    let definitionID: ItemDefinitionID = try identifier(item)
    let definition = try ItemDefinition(
        id: definitionID,
        identity: ItemIdentity(name: item, itemTypes: .appliance),
        signals: [],
        interactions: [
            try InteractionDefinition(
                id: try identifier("use"),
                name: "Use",
                advertisedBenefits: benefits,
                motiveEffects: [],
                durationSeconds: 20
            )
        ]
    )
    let catalog = try ItemDefinitionCatalog(definitions: [definition])
    return try catalog.interactionOffers(
        for: PlacedItem(
            id: try identifier("\(item)-1"), definitionID: definitionID,
            position: GridPosition(x: 0, y: 0)))
}
let eligibleOffers =
    try offers(
        item: "fridge",
        advertises: [MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: 2)])
    + offers(
        item: "television",
        advertises: [MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 3)])
// snippet.show

// snippet.motives
let levels = try MotiveLevels(levels: [
    .hunger: 20, .energy: 70, .hygiene: 80,
    .bladder: 60, .social: 55, .fun: 50,
])

let afterSnack = try MotiveSystem.fulfill(
    levels,
    with: [MotiveSignal(motiveType: .hunger, strengthPerSecond: 2)],
    overSeconds: 20
)
print(afterSnack.level(for: .hunger))  // 60.0
// snippet.end

// snippet.rank
let ranking = try AutonomyScoringSystem.rank(eligibleOffers, for: levels)

for scored in ranking.rankedOffers {
    print("\(scored.offer.itemDefinitionID.rawValue) scored \(scored.score)")
    for part in scored.contributions {
        print("  \(part.motiveType): \(part.advertisedStrengthPerSecond) x \(part.urgency)")
    }
}

if ranking.selectedOffer == nil {
    print("Nothing here is worth doing")
}
// snippet.end
