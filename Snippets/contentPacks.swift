// snippet.hide
import Foundation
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

let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30, .energy: 0.15, .hygiene: 0.20,
    .bladder: 0.35, .social: 0.10, .fun: 0.25,
])

let contentFolder = URL(fileURLWithPath: "Examples/NewbieHouse/Content")
let lotFile = URL(fileURLWithPath: "Examples/NewbieHouse/lot.xml")
let lotID: LotID = try identifier("home")
// snippet.show

// snippet.load
let folders = ["base", "newbie-extras"].map(contentFolder.appendingPathComponent)
let packs = try folders.map { folder in
    try ContentPack(loadingFrom: DirectoryContentSource(directory: folder))
}
// snippet.end

// snippet.compose
let content = try ContentComposer.compose(packs)

for conflict in content.conflicts {
    let packNames = conflict.packIDs.map(\.rawValue).joined(separator: ", ")
    print("\(packNames) all replace \(conflict.definitionID.rawValue)")
}
// snippet.end

// snippet.layout
let layout = try LotLayout(xmlData: Data(contentsOf: lotFile))
let world = try layout.makeState(
    lotID: lotID,
    catalog: content.catalog,
    missingContent: .skip
)
for item in world.skippedItems {
    print("\(item.definitionID.rawValue) isn't installed")
}
// snippet.end

// snippet.session
var session = try SimulationSession(
    state: world.state,
    content: content,
    motiveDecayRates: decayRates,
    scriptFailurePolicy: try ScriptFailurePolicy(
        cooldownSeconds: 30,
        failuresBeforeDisabling: 3,
        disabledInteractionsBeforeDisablingPack: 2
    )
)
// snippet.end

// snippet.health
let result = try session.step(bySeconds: 1)
for event in result.events {
    switch event {
    case .interactionCoolingDown(let interaction, let failureCount, let seconds):
        print("\(interaction.itemDefinitionID.rawValue) failed \(failureCount) times, resting \(seconds)s")
    case .scriptDisabled(let interaction), .interactionDisabled(let interaction):
        print("\(interaction.itemDefinitionID.rawValue) is broken")
    case .packDisabled(let packID, let reason):
        print("\(packID.rawValue) was turned off: \(reason)")
    default:
        break
    }
}
// snippet.end

// snippet.enable
let repairs = session.contentHealth.disabledPacks.keys
    .sorted { $0.rawValue < $1.rawValue }
    .map(SimulationCommand.enablePack)
try session.step(bySeconds: 0, commands: repairs)
// snippet.end
