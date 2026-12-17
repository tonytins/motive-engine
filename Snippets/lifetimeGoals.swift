// snippet.hide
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
let bettyID: SimID = try identifier("betty")
// snippet.show

// snippet.catalog
let befriended: GameEventID = try identifier("best-friend-made")
let goalID: LifetimeWantID = try identifier("social-butterfly")

let catalog = try WantFearCatalog(
    definitions: [],
    lifetimeWants: [
        try LifetimeWantDefinition(
            id: goalID,
            name: "Make two best friends",
            eventID: befriended,
            requiredMemoryCount: 2,
            recommendationTags: [try identifier("aspiration:popularity")]
        )
    ]
)
// snippet.end

// snippet.select
var aspiration = try AspirationState(simID: bobID, profile: AspirationProfile(), seed: 1)
aspiration = try LifetimeWantSystem.select(goalID, for: aspiration, catalog: catalog).state
// snippet.end

// snippet.record
let update = try LifetimeWantSystem.recordMemory(
    SWAFMemory(
        id: try identifier("memory-1"),
        eventID: befriended,
        relatedSimIDs: [bettyID]
    ),
    in: aspiration,
    catalog: catalog
)
aspiration = update.state

for case .completed(let simID, let goal) in update.events {
    print("\(simID.rawValue) achieved \(goal.rawValue)")
}
// snippet.end

// snippet.progress
if let progress = try LifetimeWantSystem.progress(of: aspiration, catalog: catalog) {
    print("\(progress.matchingMemoryCount) of \(progress.requiredMemoryCount)")  // 1 of 2
}
// snippet.end
