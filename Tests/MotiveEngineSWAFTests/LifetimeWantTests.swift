import Foundation
import MotiveEngine
import MotiveEngineSWAF
import Testing

@Suite("Lifetime wants")
struct LifetimeWantTests {
    @Test func catalogDecodesLifetimeWantsAndRecommendations() throws {
        let catalog = try WantFearCatalog(xmlData: Data("""
        <swaf>
          <entry id="chat" kind="want" name="Chat" aspiration="1" reward-points="1">
            <trigger><event id="chatted"/></trigger>
          </entry>
          <lifetime-wants>
            <lifetime-want id="raise-children" name="Raise children" event="child-raised" required-memories="3">
              <recommendation-tags><tag value="aspiration:family"/></recommendation-tags>
            </lifetime-want>
            <lifetime-want id="become-famous" name="Become famous" event="became-famous" required-memories="1">
              <recommendation-tags><tag value="aspiration:fortune"/></recommendation-tags>
            </lifetime-want>
          </lifetime-wants>
        </swaf>
        """.utf8))

        #expect(catalog.definitions.map(\.id.rawValue) == ["chat"])
        #expect(catalog.lifetimeWants.map(\.id.rawValue) == ["become-famous", "raise-children"])
        #expect(catalog.recommendedLifetimeWants(for: [try tag("aspiration:family")]).map(\.id.rawValue) == [
            "raise-children",
        ])
    }

    @Test func rejectsInvalidLifetimeWantDefinitionsAndDuplicateIDs() throws {
        #expect(throws: LifetimeWantDefinitionError.emptyName(try lifetimeWantID("goal"))) {
            try lifetimeWant("goal", name: "", event: "event")
        }
        #expect(throws: LifetimeWantDefinitionError.invalidRequiredMemoryCount(try lifetimeWantID("goal"))) {
            try lifetimeWant("goal", event: "event", requiredMemoryCount: 0)
        }
        #expect(throws: LifetimeWantCatalogError.duplicateID(try lifetimeWantID("goal"))) {
            try WantFearCatalog(
                definitions: [],
                lifetimeWants: [
                    lifetimeWant("goal", event: "event"),
                    lifetimeWant("goal", event: "another-event"),
                ]
            )
        }

        #expect(throws: LifetimeWantDefinitionError.invalidRequiredMemoryCount(try lifetimeWantID("goal"))) {
            try WantFearCatalog(xmlData: Data("""
            <swaf>
              <lifetime-wants>
                <lifetime-want id="goal" name="Goal" event="event" required-memories="0"/>
              </lifetime-wants>
            </swaf>
            """.utf8))
        }
    }

    @Test func derivesProgressFromMatchingSimMemoriesAndReportsCompletionOnce() throws {
        let definition = try lifetimeWant("raise-children", event: "child-raised", requiredMemoryCount: 2)
        let catalog = try makeCatalog([definition])
        let target = WantFearTarget.sim(try simID("child's-parent"))
        let state = try makeState(
            memories: [
                try memory("memory-1", event: "child-raised", relatedSims: ["child's-parent"]),
                try memory("memory-2", event: "child-raised", relatedSims: ["someone-else"]),
                try memory("memory-3", event: "promoted", relatedSims: ["child's-parent"]),
            ]
        )
        let selected = try LifetimeWantSystem.select(
            definition.id,
            target: target,
            for: state,
            catalog: catalog
        )

        #expect(selected.events.isEmpty)
        let progressResult = try LifetimeWantSystem.progress(of: selected.state, catalog: catalog)
        let progress = try #require(progressResult)
        #expect(progress.definitionID == definition.id)
        #expect(progress.matchingMemoryCount == 1)
        #expect(progress.requiredMemoryCount == 2)

        let completed = try LifetimeWantSystem.recordMemory(
            memory("memory-4", event: "child-raised", relatedSims: ["child's-parent"]),
            in: selected.state,
            catalog: catalog
        )
        #expect(completed.events == [.completed(simID: try simID("sim"), lifetimeWantID: definition.id)])
        #expect(completed.state.lifetimeWant == LifetimeWantState(definitionID: definition.id, target: target))
        #expect(try LifetimeWantSystem.progress(of: completed.state, catalog: catalog)?.isComplete == true)

        let afterCompletion = try LifetimeWantSystem.recordMemory(
            memory("memory-5", event: "child-raised", relatedSims: ["child's-parent"]),
            in: completed.state,
            catalog: catalog
        )
        #expect(afterCompletion.events.isEmpty)
        #expect(try LifetimeWantSystem.progress(of: afterCompletion.state, catalog: catalog)?.matchingMemoryCount == 3)
    }

    @Test func itemTargetsMatchOnlyMemoriesThatReferToThatItem() throws {
        let definition = try lifetimeWant("paint", event: "painted", requiredMemoryCount: 1)
        let catalog = try makeCatalog([definition])
        let target = WantFearTarget.item(try itemID("canvas-2"))
        let state = try makeState(memories: [
            memory("memory-1", event: "painted", relatedItems: ["canvas-1"]),
        ])
        let selected = try LifetimeWantSystem.select(
            definition.id,
            target: target,
            for: state,
            catalog: catalog
        )

        #expect(try LifetimeWantSystem.progress(of: selected.state, catalog: catalog)?.matchingMemoryCount == 0)
        let completed = try LifetimeWantSystem.recordMemory(
            memory("memory-2", event: "painted", relatedItems: ["canvas-2"]),
            in: selected.state,
            catalog: catalog
        )
        #expect(completed.events == [.completed(simID: try simID("sim"), lifetimeWantID: definition.id)])
    }

    @Test func recommendationsDoNotRestrictSelectionAndTheGameControlsReplacement() throws {
        let recommended = try lifetimeWant(
            "family",
            event: "child-raised",
            recommendationTags: [tag("aspiration:family")]
        )
        let other = try lifetimeWant(
            "famous",
            event: "became-famous",
            recommendationTags: [tag("aspiration:fortune")]
        )
        let catalog = try makeCatalog([recommended, other])
        let state = try makeState(profile: AspirationProfile(tags: [tag("aspiration:family")]))

        #expect(catalog.recommendedLifetimeWants(for: state.profile.tags).map(\.id) == [recommended.id])

        let selected = try LifetimeWantSystem.select(other.id, for: state, catalog: catalog)
        #expect(selected.state.lifetimeWant?.definitionID == other.id)
        #expect(selected.events.isEmpty)

        let replaced = try LifetimeWantSystem.select(recommended.id, for: selected.state, catalog: catalog)
        #expect(replaced.state.lifetimeWant?.definitionID == recommended.id)
    }

    @Test func restoredSelectionDerivesCompletedProgressFromRestoredMemories() throws {
        let definition = try lifetimeWant("promoted", event: "promoted")
        let catalog = try makeCatalog([definition])
        let restored = try makeState(
            memories: [memory("memory-1", event: "promoted")],
            lifetimeWant: LifetimeWantState(definitionID: definition.id)
        )

        #expect(try LifetimeWantSystem.progress(of: restored, catalog: catalog)?.isComplete == true)
        let sameSelection = try LifetimeWantSystem.select(definition.id, for: restored, catalog: catalog)
        #expect(sameSelection.events.isEmpty)
        #expect(sameSelection.state == restored)

        let newlySelected = try LifetimeWantSystem.select(
            definition.id,
            for: makeState(memories: restored.memories),
            catalog: catalog
        )
        #expect(newlySelected.events == [.completed(simID: try simID("sim"), lifetimeWantID: definition.id)])
    }

    @Test func errorsLeaveMemoryAndSelectionStateUnchanged() throws {
        let definition = try lifetimeWant("goal", event: "event")
        let catalog = try makeCatalog([definition])
        let missingCatalog = try makeCatalog([])
        let current = try makeState(
            memories: [memory("memory-1", event: "event")],
            lifetimeWant: LifetimeWantState(definitionID: definition.id)
        )

        #expect(throws: LifetimeWantError.missingDefinition(definition.id)) {
            try LifetimeWantSystem.progress(of: current, catalog: missingCatalog)
        }
        #expect(throws: LifetimeWantError.missingDefinition(definition.id)) {
            try LifetimeWantSystem.recordMemory(
                memory("memory-2", event: "event"),
                in: current,
                catalog: missingCatalog
            )
        }
        #expect(throws: SWAFMemoryError.duplicateID(try memoryID("memory-1"))) {
            try LifetimeWantSystem.recordMemory(
                memory("memory-1", event: "event"),
                in: current,
                catalog: catalog
            )
        }
        #expect(current.memories.count == 1)
        #expect(current.lifetimeWant?.definitionID == definition.id)
    }

    private func makeCatalog(_ lifetimeWants: [LifetimeWantDefinition]) throws -> WantFearCatalog {
        try WantFearCatalog(definitions: [], lifetimeWants: lifetimeWants)
    }

    private func makeState(
        profile: AspirationProfile? = nil,
        memories: [SWAFMemory] = [],
        lifetimeWant: LifetimeWantState? = nil
    ) throws -> AspirationState {
        let resolvedProfile: AspirationProfile
        if let profile {
            resolvedProfile = profile
        } else {
            resolvedProfile = try AspirationProfile()
        }
        return try AspirationState(
            simID: simID("sim"),
            profile: resolvedProfile,
            memories: memories,
            seed: 1,
            lifetimeWant: lifetimeWant
        )
    }

    private func lifetimeWant(
        _ id: String,
        name: String? = nil,
        event: String,
        requiredMemoryCount: Int = 1,
        recommendationTags: Set<SWAFTag> = []
    ) throws -> LifetimeWantDefinition {
        try LifetimeWantDefinition(
            id: lifetimeWantID(id),
            name: name ?? id,
            eventID: eventID(event),
            requiredMemoryCount: requiredMemoryCount,
            recommendationTags: recommendationTags
        )
    }

    private func memory(
        _ id: String,
        event: String,
        relatedSims: [String] = [],
        relatedItems: [String] = []
    ) throws -> SWAFMemory {
        try SWAFMemory(
            id: memoryID(id),
            eventID: eventID(event),
            relatedSimIDs: try relatedSims.map(simID),
            relatedItemIDs: try relatedItems.map(itemID)
        )
    }

    private func lifetimeWantID(_ rawValue: String) throws -> LifetimeWantID {
        try #require(LifetimeWantID(rawValue))
    }

    private func memoryID(_ rawValue: String) throws -> MemoryID {
        try #require(MemoryID(rawValue))
    }

    private func eventID(_ rawValue: String) throws -> GameEventID {
        try #require(GameEventID(rawValue))
    }

    private func simID(_ rawValue: String) throws -> SimID {
        try #require(SimID(rawValue))
    }

    private func itemID(_ rawValue: String) throws -> ItemInstanceID {
        try #require(ItemInstanceID(rawValue))
    }

    private func tag(_ rawValue: String) throws -> SWAFTag {
        try #require(SWAFTag(rawValue))
    }
}
