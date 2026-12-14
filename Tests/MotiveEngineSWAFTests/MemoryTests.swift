import MotiveEngine
import MotiveEngineSWAF
import Testing

@Suite("SWAF memories")
struct MemoryTests {
    @Test func recordsMemoriesInOrderWithoutChangingTheOriginalState() throws {
        let state = try makeState()
        let first = try memory(
            "memory-1",
            event: "married",
            relatedSim: "spouse",
            relatedItem: "wedding-ring"
        )
        let second = try memory("memory-2", event: "promoted")

        let afterFirst = try AspirationSystem.recordMemory(first, in: state)
        let afterSecond = try AspirationSystem.recordMemory(second, in: afterFirst)

        #expect(state.memories.isEmpty)
        #expect(afterFirst.memories == [first])
        #expect(afterSecond.memories == [first, second])

        let restored = try AspirationState(
            simID: state.simID,
            profile: state.profile,
            memories: afterSecond.memories,
            seed: 1
        )
        #expect(restored.memories == [first, second])
    }

    @Test func rejectsDuplicateOccurrenceIDsWhenRecordingOrRestoring() throws {
        let state = try makeState()
        let first = try memory("memory-1", event: "married")
        let duplicate = try memory("memory-1", event: "promoted")
        let recorded = try AspirationSystem.recordMemory(first, in: state)

        #expect(throws: SWAFMemoryError.duplicateID(try memoryID("memory-1"))) {
            try AspirationSystem.recordMemory(duplicate, in: recorded)
        }
        #expect(recorded.memories == [first])

        #expect(throws: SWAFMemoryError.duplicateID(try memoryID("memory-1"))) {
            try AspirationState(
                simID: simID("sim"),
                profile: AspirationProfile(),
                memories: [first, duplicate],
                seed: 1
            )
        }
    }

    @Test func occurrenceIDsAreScopedToEachSimsHistory() throws {
        let sharedMemory = try memory("event-1", event: "married")
        let firstState = try makeState(simID: "first")
        let secondState = try makeState(simID: "second")

        let firstUpdate = try AspirationSystem.recordMemory(sharedMemory, in: firstState)
        let secondUpdate = try AspirationSystem.recordMemory(sharedMemory, in: secondState)

        #expect(firstUpdate.memories == [sharedMemory])
        #expect(secondUpdate.memories == [sharedMemory])
    }

    private func makeState(simID rawValue: String = "sim") throws -> AspirationState {
        try AspirationState(
            simID: simID(rawValue),
            profile: AspirationProfile(),
            seed: 1
        )
    }

    private func memory(
        _ id: String,
        event: String,
        relatedSim: String? = nil,
        relatedItem: String? = nil
    ) throws -> SWAFMemory {
        try SWAFMemory(
            id: memoryID(id),
            eventID: gameEventID(event),
            relatedSimIDs: try relatedSim.map { [try simID($0)] } ?? [],
            relatedItemIDs: try relatedItem.map { [try itemID($0)] } ?? []
        )
    }

    private func memoryID(_ rawValue: String) throws -> MemoryID {
        try #require(MemoryID(rawValue))
    }

    private func gameEventID(_ rawValue: String) throws -> GameEventID {
        try #require(GameEventID(rawValue))
    }

    private func simID(_ rawValue: String) throws -> SimID {
        try #require(SimID(rawValue))
    }

    private func itemID(_ rawValue: String) throws -> ItemInstanceID {
        try #require(ItemInstanceID(rawValue))
    }
}
