import MotiveEngine
import MotiveEngineSWAF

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
let profile = try AspirationProfile(
    tags: [try identifier("stage:adult")],
    wantSlots: 2,
    fearSlots: 1
)
var aspiration = try AspirationState(simID: bobID, profile: profile, seed: 1)
