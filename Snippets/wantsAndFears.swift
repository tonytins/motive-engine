// snippet.hide
import MotiveEngine
import MotiveEngineSWAF

guard let simID = SimID("alex") else {
    fatalError("Example identifier must not be empty.")
}
let profile = try AspirationProfile(wantSlots: 1, fearSlots: 0)
let motives = try MotiveLevels(
    levels: Dictionary(uniqueKeysWithValues:
        MotiveType.allCases.map { ($0, 50.0) }
    )
)
// snippet.show

// snippet.state
var aspiration = try AspirationState(
    simID: simID,
    profile: profile,
    seed: 1
)
// snippet.end

// snippet.reroll
let catalog = try WantFearCatalog(definitions: [])
let update = try AspirationSystem.reroll(
    aspiration,
    catalog: catalog,
    motives: motives
)
aspiration = update.state
// snippet.end
