import MotiveEngine
import MotiveEngineSWAF

let simID = SimID("alex")!
let profile = try AspirationProfile(wantSlots: 1, fearSlots: 0)
let motives = try MotiveLevels(
    levels: Dictionary(uniqueKeysWithValues:
        MotiveType.allCases.map { ($0, 50.0) }
    )
)

var aspiration = try AspirationState(
    simID: simID,
    profile: profile,
    seed: 1
)
let catalog = try WantFearCatalog(definitions: [])
let update = try AspirationSystem.reroll(
    aspiration,
    catalog: catalog,
    motives: motives
)
aspiration = update.state
