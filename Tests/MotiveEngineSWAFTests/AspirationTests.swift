import Foundation
import MotiveEngine
import MotiveEngineSWAF
import Testing

@Suite("Wants and fears")
struct AspirationTests {
    // MARK: Catalog

    @Test func catalogDecodesEveryTriggerAndWeight() throws {
        let catalog = try WantFearCatalog(xmlData: Data("""
        <swaf>
          <entry id="get-promoted" kind="want" name="Get promoted" weight="2" reward-points="1500">
            <required-tags><tag value="stage:adult"/></required-tags>
            <tag-weights><tag value="aspiration:fortune" weight="3"/></tag-weights>
            <trigger><event id="promoted"/></trigger>
          </entry>
          <entry id="sleep" kind="want" name="Sleep in a bed" reward-points="100">
            <motive-weights><motive name="energy" weight="4"/></motive-weights>
            <trigger><interaction-completed item-definition="bed"/></trigger>
          </entry>
          <entry id="starve" kind="fear" name="Go hungry" reward-points="50">
            <trigger><motive-below name="hunger" level="10"/></trigger>
          </entry>
        </swaf>
        """.utf8))

        let promoted = try #require(catalog.definition(for: id("get-promoted")))
        #expect(promoted.trigger == .gameEvent(try #require(GameEventID("promoted"))))
        #expect(promoted.requiredTags == [try tag("stage:adult")])
        #expect(promoted.baseWeight == 2)
        #expect(promoted.tagWeights == [try tag("aspiration:fortune"): 3])
        #expect(catalog.definition(for: try id("sleep"))?.trigger == .interactionCompleted(
            itemDefinitionID: ItemDefinitionID("bed"),
            interactionDefinitionID: nil
        ))
        #expect(catalog.definition(for: try id("sleep"))?.motiveWeights == [.energy: 4])
        #expect(catalog.definition(for: try id("starve"))?.trigger == .motiveBelow(.hunger, level: 10))
        #expect(catalog.definitions.map(\.id.rawValue) == ["get-promoted", "sleep", "starve"])
    }

    @Test func unknownFieldsAreIgnoredForForwardCompatibility() throws {
        let catalog = try WantFearCatalog(xmlData: Data("""
        <swaf future="yes">
          <future/>
          <entry id="a" kind="want" name="A" reward-points="1" aspiration="1">
            <trigger future="yes"><event id="e" future="yes"/><future/></trigger>
            <future><required-tags><tag value="stage:adult"/></required-tags></future>
          </entry>
        </swaf>
        """.utf8))

        let definition = try #require(catalog.definition(for: id("a")))
        #expect(definition.trigger == .gameEvent(try #require(GameEventID("e"))))
    }

    @Test func schemaExampleParses() throws {
        let exampleURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../schema/examples/swaf.xml")
        let catalog = try WantFearCatalog(xmlData: Data(contentsOf: exampleURL))

        #expect(catalog.definitions.map(\.id.rawValue) == ["get-promoted", "go-hungry", "sleep-in-bed"])
        #expect(catalog.lifetimeWants.map(\.id.rawValue) == ["raise-children"])
    }

    @Test func newbieHouseCatalogParses() throws {
        let exampleURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Examples/NewbieHouse/swaf.xml")
        let catalog = try WantFearCatalog(xmlData: Data(contentsOf: exampleURL))

        let wantIDs = Set(catalog.definitions.map(\.id.rawValue))
        #expect(wantIDs.contains("make-a-friend"))
        #expect(wantIDs.contains("make-a-best-friend"))
        #expect(wantIDs.contains("chat-with-a-friend"))
        #expect(wantIDs.contains("bored"))
        #expect(wantIDs.contains("lose-a-friend"))
        #expect(wantIDs.contains("lose-a-best-friend"))
        let chat = try #require(catalog.definition(for: id("chat-with-a-friend")))
        #expect(
            chat.trigger
                == .interactionCompleted(
                    itemDefinitionID: ItemDefinitionID("social:chat"),
                    interactionDefinitionID: InteractionDefinitionID("chat")
                )
        )
        let lifetimeWantID = try #require(LifetimeWantID("best-friend-goal"))
        let goal = try #require(catalog.lifetimeWantDefinition(for: lifetimeWantID))
        #expect(goal.eventID == (try event("best-friend-made")))
        #expect(goal.requiredMemoryCount == 1)
    }

    @Test func catalogRejectsInvalidContent() throws {
        func decode(_ entry: String) throws {
            _ = try WantFearCatalog(xmlData: Data("<swaf>\(entry)</swaf>".utf8))
        }

        #expect(throws: WantFearCatalogError.unknownMotive("thirst")) {
            try decode(#"""
            <entry id="a" kind="want" name="A" reward-points="1">
              <motive-weights><motive name="thirst" weight="1"/></motive-weights>
              <trigger><event id="e"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearDefinitionError.invalidTrigger(try id("a"))) {
            try decode(#"<entry id="a" kind="want" name="A" reward-points="1"><trigger/></entry>"#)
        }
        #expect(throws: WantFearDefinitionError.invalidTrigger(try id("a"))) {
            try decode(#"""
            <entry id="a" kind="want" name="A" reward-points="1">
              <trigger><interaction-completed/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearDefinitionError.invalidTrigger(try id("a"))) {
            try decode(#"""
            <entry id="a" kind="want" name="A" reward-points="1">
              <trigger><event id="e"/><motive-below name="fun" level="20"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearDefinitionError.invalidTrigger(try id("a"))) {
            try decode(#"""
            <entry id="a" kind="fear" name="A" reward-points="1">
              <trigger><motive-below name="fun" level="120"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearDefinitionError.emptyName(try id("a"))) {
            try decode(#"""
            <entry id="a" kind="want" name="" reward-points="1">
              <trigger><event id="e"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearDefinitionError.invalidWeight(try id("a"))) {
            try decode(#"""
            <entry id="a" kind="want" name="A" weight="-1" reward-points="1">
              <trigger><event id="e"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearDefinitionError.invalidRewardPoints(try id("a"))) {
            try decode(#"""
            <entry id="a" kind="want" name="A" reward-points="-1">
              <trigger><event id="e"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: Error.self) {
            try decode(#"""
            <entry id="" kind="want" name="A" reward-points="1">
              <trigger><event id="e"/></trigger>
            </entry>
            """#)
        }
        #expect(throws: WantFearCatalogError.duplicateID(try id("a"))) {
            try WantFearCatalog(definitions: [
                want("a", trigger: .gameEvent(event("e"))),
                want("a", trigger: .gameEvent(event("e"))),
            ])
        }
    }

    @Test func catalogRejectsEntityDeclarations() throws {
        let xml = """
        <!DOCTYPE swaf [<!ENTITY label "Unexpected">]>
        <swaf>
          <entry id="a" kind="want" name="&label;" reward-points="1">
            <trigger><event id="e"/></trigger>
          </entry>
        </swaf>
        """

        #expect(throws: Error.self) {
            try WantFearCatalog(xmlData: Data(xml.utf8))
        }
    }

    // MARK: Rolling

    @Test func rollWeightCombinesTagsAndMotiveUrgency() throws {
        let definition = try want(
            "nap",
            trigger: .gameEvent(event("napped")),
            requiredTags: [tag("stage:adult")],
            baseWeight: 1,
            tagWeights: [tag("trait:lazy"): 2, tag("trait:active"): -5],
            motiveWeights: [.energy: 4]
        )
        let adult = try tag("stage:adult")

        #expect(definition.rollWeight(tags: [], motives: try motives()) == 0)
        #expect(definition.rollWeight(tags: [adult], motives: try motives()) == 1 + 4 * 0.5)
        #expect(definition.rollWeight(tags: [adult, try tag("trait:lazy")], motives: try motives([.energy: 0])) == 7)
        #expect(definition.rollWeight(tags: [adult, try tag("trait:active")], motives: try motives()) == 0)
    }

    @Test func rerollIsRepeatableForASeedAndFillsEachSlotOnce() throws {
        let catalog = try makeCatalog()
        let first = try AspirationSystem.reroll(makeState(seed: 7), catalog: catalog, motives: motives())
        let second = try AspirationSystem.reroll(makeState(seed: 7), catalog: catalog, motives: motives())

        #expect(first == second)
        #expect(first.events == [.boardRerolled(simID: try simID())])
        #expect(first.state.wants.count == 2)
        #expect(first.state.fears.count == 1)
        #expect(Set(first.state.wants.map(\.definitionID)).count == 2)
        let wantIDs = Set(catalog.definitions.filter { $0.kind == .want }.map(\.id))
        #expect(first.state.wants.allSatisfy { wantIDs.contains($0.definitionID) })
    }

    @Test func tiredSimsRollTheSleepWant() throws {
        // Only the sleep want has weight when energy is the only urgent need.
        let catalog = try WantFearCatalog(definitions: [
            want("sleep", trigger: .gameEvent(event("slept")), baseWeight: 0, motiveWeights: [.energy: 1]),
            want("party", trigger: .gameEvent(event("partied")), baseWeight: 0, motiveWeights: [.fun: 1]),
        ])
        let profile = try AspirationProfile(wantSlots: 1, fearSlots: 0)
        let state = try AspirationState(simID: simID(), profile: profile, seed: 1)

        let rolled = try AspirationSystem.reroll(
            state,
            catalog: catalog,
            motives: motives([.energy: 10, .fun: 100])
        )

        #expect(rolled.state.wants == [WantFearSlot(definitionID: try id("sleep"))])
    }

    @Test func slotsStayEmptyWhenTooFewEntriesAreEligible() throws {
        let catalog = try WantFearCatalog(definitions: [
            want("teen-only", trigger: .gameEvent(event("e")), requiredTags: [tag("stage:teen")]),
        ])

        let rolled = try AspirationSystem.reroll(makeState(), catalog: catalog, motives: motives())

        #expect(rolled.state.wants.isEmpty)
        #expect(rolled.state.fears.isEmpty)
    }

    // MARK: Fulfillment

    @Test func completedInteractionsFulfillWantsAndRerollThatSlot() throws {
        let catalog = try makeCatalog()
        var state = try makeState()
        state = try board(state, wants: ["sleep", "promoted"], fears: ["starve"])

        let update = try AspirationSystem.observe(
            state,
            events: [completedAction(item: "bed", interaction: "sleep")],
            catalog: catalog,
            motives: motives()
        )

        #expect(update.events == [
            .wantFulfilled(simID: try simID(), wantFearID: try id("sleep"), aspirationChange: 5, rewardPointChange: 5),
        ])
        #expect(update.state.aspiration == 55)
        #expect(update.state.rewardPoints == 5)
        #expect(update.state.wants[1] == WantFearSlot(definitionID: try id("promoted")))
        #expect(update.state.wants[0].definitionID != (try id("sleep")))
        #expect(update.state.wants[0].definitionID != (try id("promoted")))
        #expect(update.state.fears == state.fears)
    }

    @Test func otherSimsAndUnfinishedActionsDoNotFulfillWants() throws {
        let catalog = try makeCatalog()
        let state = try board(makeState(), wants: ["sleep"], fears: [])

        let update = try AspirationSystem.observe(
            state,
            events: [
                completedAction(item: "bed", interaction: "sleep", simID: "someone-else"),
                completedAction(item: "bed", interaction: "sleep", completed: false),
            ],
            catalog: catalog,
            motives: motives()
        )

        #expect(update.events.isEmpty)
        #expect(update.state == state)
    }

    @Test func realizedFearsLowerAspirationAndRewardPointsWithoutGoingNegative() throws {
        let catalog = try makeCatalog()
        var state = try makeState(aspiration: 4, rewardPoints: 5)
        state = try board(state, wants: [], fears: ["starve"])

        let update = try AspirationSystem.observe(state, events: [], catalog: catalog, motives: motives([.hunger: 5]))

        #expect(update.events == [
            .fearRealized(simID: try simID(), wantFearID: try id("starve"), aspirationChange: -4, rewardPointChange: -5),
        ])
        #expect(update.state.aspiration == 0)
        #expect(update.state.rewardPoints == 0)
    }

    @Test func gameEventsAndDirectFulfillmentUseTheSameRules() throws {
        let catalog = try makeCatalog()
        let state = try board(makeState(), wants: ["promoted", "sleep"], fears: [])

        let reported = try AspirationSystem.report(event("promoted"), to: state, catalog: catalog, motives: motives())
        let direct = try AspirationSystem.fulfill(id("promoted"), in: state, catalog: catalog, motives: motives())

        #expect(reported == direct)
        #expect(reported.state.aspiration == 70)
        #expect(throws: AspirationError.notOnBoard(try id("starve"))) {
            try AspirationSystem.fulfill(id("starve"), in: state, catalog: catalog, motives: motives())
        }
        #expect(try AspirationSystem.report(event("unrelated"), to: state, catalog: catalog, motives: motives()).state == state)
    }

    @Test func relatedLifetimeWantAddsHalfRewardPointsForMatchingEventAndTarget() throws {
        let target = WantFearTarget.sim(try #require(SimID("new-friend")))
        let otherTarget = WantFearTarget.sim(try #require(SimID("other-friend")))
        let friendshipEvent = try event("became-friends")
        let lifetimeWant = try LifetimeWantDefinition(
            id: #require(LifetimeWantID("make-a-friend")),
            name: "Make a friend",
            eventID: friendshipEvent,
            requiredMemoryCount: 1
        )
        let want = try want("become-friends", trigger: .gameEvent(friendshipEvent), rewardPoints: 21)
        let catalog = try WantFearCatalog(definitions: [want], lifetimeWants: [lifetimeWant])
        let profile = try AspirationProfile(wantSlots: 1, fearSlots: 0)

        func state(lifetimeTarget: WantFearTarget?, lifetimeEvent: GameEventID = friendshipEvent) throws -> AspirationState {
            let goal: LifetimeWantDefinition
            if lifetimeEvent == friendshipEvent {
                goal = lifetimeWant
            } else {
                goal = try LifetimeWantDefinition(
                    id: #require(LifetimeWantID("become-famous")),
                    name: "Become famous",
                    eventID: lifetimeEvent,
                    requiredMemoryCount: 1
                )
            }
            return try AspirationState(
                simID: simID(),
                profile: profile,
                wants: [WantFearSlot(definitionID: want.id, target: target)],
                aspiration: 40,
                seed: 1,
                lifetimeWant: LifetimeWantState(definitionID: goal.id, target: lifetimeTarget)
            )
        }

        let matchingState = try state(lifetimeTarget: target)
        let matching = try AspirationSystem.report(
            friendshipEvent,
            to: matchingState,
            target: target,
            catalog: catalog,
            motives: motives()
        )
        #expect(matching.events == [
            .wantFulfilled(
                simID: matchingState.simID,
                wantFearID: want.id,
                aspirationChange: 21,
                rewardPointChange: 31
            ),
        ])
        #expect(matching.state.aspiration == 61)
        #expect(matching.state.rewardPoints == 31)

        let targetMismatchState = try state(lifetimeTarget: otherTarget)
        let targetMismatch = try AspirationSystem.report(
            friendshipEvent,
            to: targetMismatchState,
            target: target,
            catalog: catalog,
            motives: motives()
        )
        #expect(targetMismatch.events == [
            .wantFulfilled(
                simID: targetMismatchState.simID,
                wantFearID: want.id,
                aspirationChange: 21,
                rewardPointChange: 21
            ),
        ])

        let eventMismatchState = try state(lifetimeTarget: target, lifetimeEvent: event("became-famous"))
        let eventMismatchCatalog = try WantFearCatalog(
            definitions: [want],
            lifetimeWants: [
                LifetimeWantDefinition(
                    id: #require(LifetimeWantID("become-famous")),
                    name: "Become famous",
                    eventID: event("became-famous"),
                    requiredMemoryCount: 1
                ),
            ]
        )
        let eventMismatch = try AspirationSystem.report(
            friendshipEvent,
            to: eventMismatchState,
            target: target,
            catalog: eventMismatchCatalog,
            motives: motives()
        )
        #expect(eventMismatch.events.first == .wantFulfilled(
            simID: eventMismatchState.simID,
            wantFearID: want.id,
            aspirationChange: 21,
            rewardPointChange: 21
        ))
    }

    @Test func fearCanMakeRewardBalanceNegativeWhenProfileAllowsAndOverflowIsReported() throws {
        let fear = try WantFearDefinition(
            id: id("starve"),
            kind: .fear,
            name: "Go hungry",
            trigger: .motiveBelow(.hunger, level: 10),
            rewardPoints: 25
        )
        let want = try WantFearDefinition(
            id: id("get-rich"),
            kind: .want,
            name: "Get rich",
            trigger: .gameEvent(event("earned")),
            rewardPoints: 1
        )
        let catalog = try WantFearCatalog(definitions: [fear, want])
        let profile = try AspirationProfile(
            wantSlots: 0,
            fearSlots: 1,
            allowsNegativeRewardPoints: true
        )
        let state = try AspirationState(
            simID: simID(),
            profile: profile,
            fears: [WantFearSlot(definitionID: fear.id)],
            aspiration: 25,
            rewardPoints: 10,
            seed: 1
        )
        let update = try AspirationSystem.observe(
            state,
            events: [],
            catalog: catalog,
            motives: motives([.hunger: 5])
        )

        #expect(update.events == [
            .fearRealized(
                simID: state.simID,
                wantFearID: fear.id,
                aspirationChange: -25,
                rewardPointChange: -25
            ),
        ])
        #expect(update.state.rewardPoints == -15)

        let overflowState = try AspirationState(
            simID: simID(),
            profile: profile,
            fears: [WantFearSlot(definitionID: fear.id)],
            rewardPoints: .min,
            seed: 1
        )
        #expect(throws: AspirationError.rewardPointsOverflow) {
            try AspirationSystem.observe(
                overflowState,
                events: [],
                catalog: catalog,
                motives: motives([.hunger: 5])
            )
        }
        #expect(overflowState.rewardPoints == .min)
        #expect(overflowState.fears == [WantFearSlot(definitionID: fear.id)])

        let overflowWantState = try AspirationState(
            simID: simID(),
            profile: profile,
            wants: [WantFearSlot(definitionID: want.id)],
            rewardPoints: .max,
            seed: 1
        )
        #expect(throws: AspirationError.rewardPointsOverflow) {
            try AspirationSystem.report(
                event("earned"),
                to: overflowWantState,
                catalog: catalog,
                motives: motives()
            )
        }
        #expect(overflowWantState.rewardPoints == .max)
        #expect(overflowWantState.wants == [WantFearSlot(definitionID: want.id)])
    }

    @Test func itemTargetsMatchOnlyTheSamePlacedItem() throws {
        let catalog = try makeCatalog()
        let state = try board(makeState(), wants: ["sleep"], fears: [])
        let target = WantFearTarget.item(try #require(ItemInstanceID("bed-2")))
        let targeted = try AspirationSystem.setTarget(
            target,
            for: id("sleep"),
            in: state,
            catalog: catalog
        )

        let otherBed = try AspirationSystem.observe(
            targeted,
            events: [completedAction(item: "bed", interaction: "sleep", itemInstanceID: "bed-1")],
            catalog: catalog,
            motives: motives()
        )
        #expect(otherBed.events.isEmpty)
        #expect(otherBed.state == targeted)

        let targetBed = try AspirationSystem.observe(
            targeted,
            events: [completedAction(item: "bed", interaction: "sleep", itemInstanceID: "bed-2")],
            catalog: catalog,
            motives: motives()
        )
        #expect(targetBed.events == [
            .wantFulfilled(
                simID: try simID(),
                wantFearID: try id("sleep"),
                aspirationChange: 5,
                rewardPointChange: 5
            ),
        ])
    }

    @Test func gameEventTargetsMatchExactlyAndUntargetedEntriesRemainWildcards() throws {
        let targetFear = try WantFearDefinition(
            id: id("met-target"),
            kind: .fear,
            name: "Met the target",
            trigger: .gameEvent(event("met-target")),
            rewardPoints: 4
        )
        let catalog = try WantFearCatalog(definitions: makeCatalog().definitions + [targetFear])
        let state = try board(makeState(), wants: ["promoted", "chat"], fears: ["met-target"])
        let targetSim = WantFearTarget.sim(try #require(SimID("target")))
        let otherSim = WantFearTarget.sim(try #require(SimID("other")))
        let targeted = try AspirationSystem.setTarget(
            targetSim,
            for: id("promoted"),
            in: state,
            catalog: catalog
        )
        let withTargetedFear = try AspirationSystem.setTarget(
            targetSim,
            for: id("met-target"),
            in: targeted,
            catalog: catalog
        )

        let missingTarget = try AspirationSystem.report(
            event("promoted"),
            to: withTargetedFear,
            catalog: catalog,
            motives: motives()
        )
        #expect(missingTarget.state == withTargetedFear)

        let otherTarget = try AspirationSystem.report(
            event("promoted"),
            to: withTargetedFear,
            target: otherSim,
            catalog: catalog,
            motives: motives()
        )
        #expect(otherTarget.state == withTargetedFear)

        let matchedWant = try AspirationSystem.report(
            event("promoted"),
            to: withTargetedFear,
            target: targetSim,
            catalog: catalog,
            motives: motives()
        )
        #expect(matchedWant.events == [
            .wantFulfilled(
                simID: try simID(),
                wantFearID: try id("promoted"),
                aspirationChange: 20,
                rewardPointChange: 20
            ),
        ])

        let matchedFear = try AspirationSystem.report(
            event("met-target"),
            to: withTargetedFear,
            target: targetSim,
            catalog: catalog,
            motives: motives()
        )
        #expect(matchedFear.events == [
            .fearRealized(
                simID: try simID(),
                wantFearID: try id("met-target"),
                aspirationChange: -4,
                rewardPointChange: 0
            ),
        ])

        let wildcard = try AspirationSystem.report(
            event("chatted"),
            to: withTargetedFear,
            target: otherSim,
            catalog: catalog,
            motives: motives()
        )
        #expect(wildcard.events == [
            .wantFulfilled(
                simID: try simID(),
                wantFearID: try id("chat"),
                aspirationChange: 1,
                rewardPointChange: 1
            ),
        ])
    }

    @Test func targetsSurviveLockingRerollAndAgingAndCanBeCleared() throws {
        let catalog = try makeCatalog()
        let state = try board(makeState(), wants: ["promoted"], fears: [])
        let target = WantFearTarget.sim(try #require(SimID("target")))
        let assigned = try AspirationSystem.setTarget(
            target,
            for: id("promoted"),
            in: state,
            catalog: catalog
        )
        let locked = try AspirationSystem.lock(id("promoted"), in: assigned)
        let rerolled = try AspirationSystem.reroll(locked, catalog: catalog, motives: motives())
        let aged = try AspirationSystem.advance(rerolled.state, bySeconds: 2)

        #expect(rerolled.state.wants.first?.target == target)
        #expect(aged.state.wants.first?.target == target)
        #expect(try AspirationSystem.unlock(id("promoted"), in: aged.state).wants.first?.target == target)

        let cleared = try AspirationSystem.setTarget(
            nil,
            for: id("promoted"),
            in: aged.state,
            catalog: catalog
        )
        #expect(cleared.wants.first?.target == nil)
    }

    @Test func incompatibleTargetsAreReportedWithoutChangingState() throws {
        let catalog = try makeCatalog()
        let state = try board(makeState(), wants: ["sleep"], fears: ["starve"])
        let targetSim = WantFearTarget.sim(try #require(SimID("target")))
        let targetItem = WantFearTarget.item(try #require(ItemInstanceID("bed-1")))

        #expect(throws: WantFearTargetError.incompatibleTarget(
            wantFearID: try id("sleep"),
            target: targetSim
        )) {
            try AspirationSystem.setTarget(targetSim, for: id("sleep"), in: state, catalog: catalog)
        }
        #expect(throws: WantFearTargetError.incompatibleTarget(
            wantFearID: try id("starve"),
            target: targetItem
        )) {
            try AspirationSystem.setTarget(targetItem, for: id("starve"), in: state, catalog: catalog)
        }
        #expect(throws: AspirationError.notOnBoard(try id("missing"))) {
            try AspirationSystem.setTarget(targetSim, for: id("missing"), in: state, catalog: catalog)
        }
        #expect(state.wants.first?.target == nil)

        let restoredInvalidTarget = try AspirationState(
            simID: state.simID,
            profile: state.profile,
            wants: [WantFearSlot(definitionID: id("sleep"), target: targetSim)],
            fears: state.fears,
            seed: 1
        )
        #expect(throws: WantFearTargetError.incompatibleTarget(
            wantFearID: try id("sleep"),
            target: targetSim
        )) {
            try AspirationSystem.observe(
                restoredInvalidTarget,
                events: [],
                catalog: catalog,
                motives: motives()
            )
        }
        #expect(restoredInvalidTarget.wants.first?.target == targetSim)
    }

    @Test func untrackedSimsEarnPointsWithoutMovingTheBar() throws {
        let catalog = try makeCatalog()
        let profile = try AspirationProfile(wantSlots: 2, fearSlots: 1, tracksAspiration: false)
        let state = try board(
            AspirationState(simID: simID(), profile: profile, seed: 1),
            wants: ["promoted"],
            fears: []
        )

        let update = try AspirationSystem.report(event("promoted"), to: state, catalog: catalog, motives: motives())
        let decayed = try AspirationSystem.decay(state, ratePerSecond: 1, overSeconds: 10)

        #expect(update.state.aspiration == 50)
        #expect(update.state.rewardPoints == 20)
        #expect(decayed.aspiration == 50)
    }

    // MARK: Locking and decay

    @Test func lockedEntriesSurviveRerollsUntilFulfilled() throws {
        let catalog = try makeCatalog()
        var state = try board(makeState(), wants: ["sleep", "promoted"], fears: ["starve"])
        state = try AspirationSystem.lock(id("promoted"), in: state)

        #expect(throws: AspirationError.lockLimitReached) {
            try AspirationSystem.lock(id("sleep"), in: state)
        }
        #expect(try AspirationSystem.lock(id("promoted"), in: state) == state)

        for _ in 0 ..< 5 {
            state = try AspirationSystem.reroll(state, catalog: catalog, motives: motives()).state
            #expect(state.wants.first == WantFearSlot(definitionID: try id("promoted"), isLocked: true))
        }

        let fulfilled = try AspirationSystem.report(event("promoted"), to: state, catalog: catalog, motives: motives())
        #expect(!fulfilled.state.wants.contains { $0.isLocked })

        let unlocked = try AspirationSystem.unlock(id("promoted"), in: state)
        #expect(!unlocked.wants.contains { $0.isLocked })
        #expect(throws: AspirationError.notOnBoard(try id("not-shown"))) {
            try AspirationSystem.unlock(id("not-shown"), in: state)
        }
    }

    @Test func lockedEntriesAreKeptWhenSlotsShrink() throws {
        let catalog = try makeCatalog()
        var state = try board(makeState(), wants: ["sleep", "promoted"], fears: [])
        state = try AspirationSystem.lock(id("sleep"), in: state)
        state.profile = try AspirationProfile(wantSlots: 0, fearSlots: 0)

        let rerolled = try AspirationSystem.reroll(state, catalog: catalog, motives: motives())

        #expect(rerolled.state.wants == [WantFearSlot(definitionID: try id("sleep"), isLocked: true)])
    }

    @Test func aspirationDecaysAndRejectsInvalidInput() throws {
        let state = try makeState(aspiration: 10)

        #expect(try AspirationSystem.decay(state, ratePerSecond: 0.5, overSeconds: 10).aspiration == 5)
        #expect(try AspirationSystem.decay(state, ratePerSecond: 5, overSeconds: 10).aspiration == 0)
        #expect(throws: AspirationError.invalidDecay) {
            try AspirationSystem.decay(state, ratePerSecond: -1, overSeconds: 1)
        }
        #expect(throws: AspirationError.invalidDecay) {
            try AspirationSystem.decay(state, ratePerSecond: 1, overSeconds: .infinity)
        }
    }

    @Test func stateAndProfileRejectInvalidValues() throws {
        #expect(throws: AspirationError.invalidProfile) {
            try AspirationProfile(wantSlots: -1)
        }
        #expect(throws: AspirationError.invalidAspiration) {
            try makeState(aspiration: 101)
        }
        #expect(throws: AspirationError.invalidRewardPoints) {
            try makeState(rewardPoints: -1)
        }

        let catalog = try makeCatalog()
        let state = try board(makeState(), wants: ["sleep"], fears: [])
        let emptyCatalog = try WantFearCatalog(definitions: [])
        #expect(throws: AspirationError.missingDefinition(try id("sleep"))) {
            try AspirationSystem.observe(state, events: [], catalog: emptyCatalog, motives: motives())
        }

        let misfiled = try board(makeState(), wants: ["starve"], fears: [])
        #expect(throws: AspirationError.kindMismatch(try id("starve"))) {
            try AspirationSystem.observe(misfiled, events: [], catalog: catalog, motives: motives())
        }
        #expect(throws: AspirationError.duplicateBoardEntry(try id("sleep"))) {
            try AspirationState(
                simID: simID(),
                profile: AspirationProfile(),
                wants: [WantFearSlot(definitionID: id("sleep"))],
                fears: [WantFearSlot(definitionID: id("sleep"))],
                seed: 1
            )
        }
    }

    // MARK: Wish mode

    @Test func wishModeFulfillsOnlyPromisedEntries() throws {
        let catalog = try makeCatalog()
        let profile = try wishProfile()
        var state = try AspirationState(
            simID: simID(),
            profile: profile,
            wants: [WantFearSlot(definitionID: id("sleep")), WantFearSlot(definitionID: id("promoted"))],
            seed: 1
        )

        let unpromised = try AspirationSystem.report(event("promoted"), to: state, catalog: catalog, motives: motives())
        #expect(unpromised.events.isEmpty)
        #expect(unpromised.state == state)
        #expect(try AspirationSystem.fulfill(id("promoted"), in: state, catalog: catalog, motives: motives()).state == state)

        state = try AspirationSystem.lock(id("promoted"), in: state)
        let promised = try AspirationSystem.report(event("promoted"), to: state, catalog: catalog, motives: motives())

        #expect(promised.events == [
            .wantFulfilled(simID: try simID(), wantFearID: try id("promoted"), aspirationChange: 0, rewardPointChange: 20),
        ])
        #expect(promised.state.aspiration == 50)
    }

    @Test func unpromisedOffersExpireAndLeaveTheirSlotEmpty() throws {
        var state = try AspirationState(
            simID: simID(),
            profile: wishProfile(),
            wants: [WantFearSlot(definitionID: id("sleep")), WantFearSlot(definitionID: id("promoted"))],
            seed: 1
        )
        state = try AspirationSystem.lock(id("promoted"), in: state)

        let early = try AspirationSystem.advance(state, bySeconds: 9)
        #expect(early.events.isEmpty)
        #expect(early.state.wants.map(\.ageSeconds) == [9, 9])

        let expired = try AspirationSystem.advance(early.state, bySeconds: 1)
        #expect(expired.events == [.offerExpired(simID: try simID(), wantFearID: try id("sleep"))])
        #expect(expired.state.wants == [WantFearSlot(definitionID: try id("promoted"), isLocked: true, ageSeconds: 10)])

        let refilled = try AspirationSystem.reroll(expired.state, catalog: makeCatalog(), motives: motives())
        #expect(refilled.state.wants.count == 2)
        #expect(refilled.state.wants.first?.ageSeconds == 10)
        #expect(refilled.state.wants.last?.ageSeconds == 0)
    }

    @Test func entriesOnlyAgeWithoutAnOfferLifetime() throws {
        let state = try board(makeState(), wants: ["sleep"], fears: [])

        let update = try AspirationSystem.advance(state, bySeconds: 1_000)

        #expect(update.events.isEmpty)
        #expect(update.state.wants == [WantFearSlot(definitionID: try id("sleep"), ageSeconds: 1_000)])
        #expect(throws: AspirationError.invalidElapsedTime) {
            try AspirationSystem.advance(state, bySeconds: -1)
        }
    }

    @Test func cancelRemovesPromisedAndOfferedEntries() throws {
        var state = try board(makeState(), wants: ["sleep", "promoted"], fears: ["starve"])
        state = try AspirationSystem.lock(id("promoted"), in: state)

        state = try AspirationSystem.cancel(id("promoted"), in: state)
        state = try AspirationSystem.cancel(id("starve"), in: state)

        #expect(state.wants == [WantFearSlot(definitionID: try id("sleep"))])
        #expect(state.fears.isEmpty)
        #expect(throws: AspirationError.notOnBoard(try id("promoted"))) {
            try AspirationSystem.cancel(id("promoted"), in: state)
        }
    }

    @Test func fulfilledWishesGrantTheFulfillmentBuff() throws {
        let catalog = try makeCatalog()
        let buff = try TimedBuff(
            id: #require(BuffID("fulfilled")),
            signals: [MotiveSignal(motiveType: .fun, strengthPerSecond: 1)],
            durationSeconds: 60
        )
        let profile = try AspirationProfile(wantSlots: 2, fearSlots: 1, fulfillmentBuff: buff)
        let state = try AspirationState(
            simID: simID(),
            profile: profile,
            wants: [WantFearSlot(definitionID: id("sleep")), WantFearSlot(definitionID: id("promoted"))],
            fears: [WantFearSlot(definitionID: id("starve"))],
            seed: 1
        )

        // Two wants fulfilled together grant the buff once.
        let wants = try AspirationSystem.observe(
            state,
            events: [completedAction(item: "bed", interaction: "sleep")],
            catalog: catalog,
            motives: motives()
        )
        let both = try AspirationSystem.report(event("promoted"), to: wants.state, catalog: catalog, motives: motives())
        let fear = try AspirationSystem.observe(state, events: [], catalog: catalog, motives: motives([.hunger: 5]))

        #expect(wants.grantedBuffs == [buff])
        #expect(wants.commands == [.applyBuff(simID: try simID(), buff: buff)])
        #expect(both.grantedBuffs == [buff])
        #expect(fear.grantedBuffs.isEmpty)
        #expect(try AspirationSystem.reroll(state, catalog: catalog, motives: motives()).commands.isEmpty)
    }

    @Test func fulfillmentBuffCommandsDriveTheSession() throws {
        let simID = try simID()
        let buff = try TimedBuff(
            id: #require(BuffID("fulfilled")),
            signals: [MotiveSignal(motiveType: .fun, strengthPerSecond: 1)],
            durationSeconds: 60
        )
        let state = try AspirationState(
            simID: simID,
            profile: AspirationProfile(wantSlots: 1, fearSlots: 0, fulfillmentBuff: buff),
            wants: [WantFearSlot(definitionID: id("promoted"))],
            seed: 1
        )
        let update = try AspirationSystem.report(event("promoted"), to: state, catalog: makeCatalog(), motives: motives())
        var session = try SimulationSession(
            state: SimulationState(
                sims: [SimStateData(id: simID, motives: motives(), posture: .standing)],
                households: [],
                lots: []
            ),
            itemCatalog: ItemDefinitionCatalog(definitions: []),
            motiveDecayRates: MotiveDecayRates(ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            ))
        )

        try session.step(bySeconds: 10, commands: update.commands)

        #expect(session.state.sim(for: simID)?.motives.level(for: .fun) == 60)
    }

    @Test func wishProfilesRejectInvalidLifetimesAndRestoredAges() throws {
        #expect(throws: AspirationError.invalidProfile) {
            try AspirationProfile(offerLifetimeSeconds: 0)
        }
        #expect(throws: AspirationError.invalidProfile) {
            try AspirationProfile(offerLifetimeSeconds: .infinity)
        }
        #expect(throws: AspirationError.invalidSlotAge(try id("sleep"))) {
            try AspirationState(
                simID: simID(),
                profile: AspirationProfile(),
                wants: [WantFearSlot(definitionID: id("sleep"), ageSeconds: -1)],
                seed: 1
            )
        }
    }

    // MARK: - Fixtures

    /// Wish-style behavior: no fears or aspiration bar, four promises, and
    /// offers that expire after ten seconds.
    private func wishProfile() throws -> AspirationProfile {
        try AspirationProfile(
            wantSlots: 2,
            fearSlots: 0,
            lockLimit: 4,
            tracksAspiration: false,
            requiresPromise: true,
            offerLifetimeSeconds: 10
        )
    }

    /// Three wants and two fears, with simple triggers.
    private func makeCatalog() throws -> WantFearCatalog {
        try WantFearCatalog(definitions: [
            want(
                "sleep",
                trigger: .interactionCompleted(itemDefinitionID: ItemDefinitionID("bed"), interactionDefinitionID: nil),
                rewardPoints: 5
            ),
            want("promoted", trigger: .gameEvent(event("promoted")), rewardPoints: 20),
            want("chat", trigger: .gameEvent(event("chatted"))),
            WantFearDefinition(
                id: id("starve"),
                kind: .fear,
                name: "Go hungry",
                trigger: .motiveBelow(.hunger, level: 10),
                rewardPoints: 10
            ),
            WantFearDefinition(
                id: id("starve-twice"),
                kind: .fear,
                name: "Go hungry again",
                trigger: .motiveBelow(.hunger, level: 1),
                rewardPoints: 10
            ),
        ])
    }

    private func want(
        _ rawID: String,
        trigger: WantFearTrigger,
        requiredTags: Set<SWAFTag> = [],
        baseWeight: Double = 1,
        tagWeights: [SWAFTag: Double] = [:],
        motiveWeights: [MotiveType: Double] = [:],
        rewardPoints: Int = 1
    ) throws -> WantFearDefinition {
        try WantFearDefinition(
            id: id(rawID),
            kind: .want,
            name: rawID,
            trigger: trigger,
            requiredTags: requiredTags,
            baseWeight: baseWeight,
            tagWeights: tagWeights,
            motiveWeights: motiveWeights,
            rewardPoints: rewardPoints
        )
    }

    private func makeState(aspiration: Double = 50, rewardPoints: Int = 0, seed: UInt64 = 1) throws -> AspirationState {
        try AspirationState(
            simID: simID(),
            profile: AspirationProfile(wantSlots: 2, fearSlots: 1),
            aspiration: aspiration,
            rewardPoints: rewardPoints,
            seed: seed
        )
    }

    /// Restores a known board, as a game would when loading a save.
    private func board(
        _ state: AspirationState,
        wants: [String],
        fears: [String]
    ) throws -> AspirationState {
        try AspirationState(
            simID: state.simID,
            profile: state.profile,
            wants: wants.map { WantFearSlot(definitionID: try id($0)) },
            fears: fears.map { WantFearSlot(definitionID: try id($0)) },
            aspiration: state.aspiration,
            rewardPoints: state.rewardPoints,
            seed: 1
        )
    }

    private func completedAction(
        item: String,
        interaction: String,
        itemInstanceID rawItemInstanceID: String? = nil,
        simID rawSimID: String = "sim",
        completed: Bool = true
    ) throws -> SimulationEvent {
        let definitionID = try #require(ItemDefinitionID(item))
        let catalog = try ItemDefinitionCatalog(definitions: [
            ItemDefinition(
                id: definitionID,
                identity: ItemIdentity(name: item, itemTypes: .bed),
                signals: [],
                interactions: [
                    InteractionDefinition(
                        id: #require(InteractionDefinitionID(interaction)),
                        name: interaction,
                        advertisedBenefits: [],
                        motiveEffects: [],
                        durationSeconds: 1
                    ),
                ]
            ),
        ])
        let placed = PlacedItem(
            id: try #require(ItemInstanceID(rawItemInstanceID ?? "\(item)-1")),
            definitionID: definitionID,
            position: GridPosition(x: 0, y: 0)
        )
        let offer = try #require(catalog.interactionOffers(for: placed).first)
        let started = InteractionActionSystem.start(offer, initiatedBy: .autonomy)
        let action = completed
            ? try InteractionActionSystem.advance(started, motives: motives(), bySeconds: 1).action
            : started
        return .actionChanged(simID: try #require(SimID(rawSimID)), action: action)
    }

    private func motives(_ overrides: [MotiveType: Double] = [:]) throws -> MotiveLevels {
        var levels = Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 50.0) })
        levels.merge(overrides) { _, override in override }
        return try MotiveLevels(levels: levels)
    }

    private func simID() throws -> SimID {
        try #require(SimID("sim"))
    }

    private func id(_ rawValue: String) throws -> WantFearID {
        try #require(WantFearID(rawValue))
    }

    private func tag(_ rawValue: String) throws -> SWAFTag {
        try #require(SWAFTag(rawValue))
    }

    private func event(_ rawValue: String) throws -> GameEventID {
        try #require(GameEventID(rawValue))
    }
}
