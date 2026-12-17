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

let sim = SimStateData(
    id: try identifier("bob"),
    motives: try MotiveLevels(levels: [
        .hunger: 20, .energy: 70, .hygiene: 80,
        .bladder: 60, .social: 55, .fun: 40,
    ]),
    posture: .standing
)
let fridgeID: ItemDefinitionID = try identifier("fridge")
// snippet.show

// snippet.compile
let script = try InteractionScript(source: """
    state default
        func stateEntry()
            if sim.hunger < 30
                effect.fulfill("hunger", 3)
            else
                effect.fulfill("hunger", 2)
            end
        end
    end
    """)
// snippet.end

// snippet.attach
let eat = try InteractionDefinition(
    id: try identifier("eat"),
    name: "Have a Snack",
    advertisedBenefits: [MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: 2)],
    motiveEffects: [MotiveSignal(motiveType: .hunger, strengthPerSecond: 2)],
    durationSeconds: 20,
    script: script
)
// snippet.end

// snippet.hide
let fridge = try ItemDefinition(
    id: fridgeID,
    identity: ItemIdentity(name: "Fridge", itemTypes: .appliance),
    signals: [],
    interactions: [eat]
)
let offers = try ItemDefinitionCatalog(definitions: [fridge]).interactionOffers(
    for: PlacedItem(
        id: try identifier("fridge-1"), definitionID: fridgeID, position: GridPosition(x: 0, y: 0)))
// snippet.show

// snippet.evaluate
for offer in offers {
    let result = try InteractionScriptSystem.evaluate(
        script,
        input: InteractionScriptInput(sim: sim, offer: offer)
    )
    print(result.motiveEffects)  // hunger at 3 per second
}
// snippet.end

// snippet.run
let lines = try RobustaVM.run("""
    state default
        func stateEntry()
            print "Hello, Sims"
        end
    end
    """)
print(lines)  // ["Hello, Sims"]
// snippet.end
