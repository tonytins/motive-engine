import Foundation
import MotiveEngine
import Testing

@Suite("Public Motive API")
struct PublicMotiveAPITests {
    @Test func clientsCanConstructAndTransformMotiveData() throws {
        let levels = try MotiveLevels(
            levels: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 50.0) }
            )
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 1.0) }
            )
        )

        let decayed = try MotiveSystem.decay(levels, using: decayRates, overSeconds: 5)
        let fulfilled = try MotiveSystem.fulfill(
            decayed,
            with: [MotiveSignal(motiveType: .hunger, strengthPerSecond: 2)],
            overSeconds: 5
        )

        #expect(fulfilled.level(for: .hunger) == 55)
        #expect(fulfilled.level(for: .energy) == 45)
    }

    @Test func definitionCatalogAndPlacedInstancesUseDifferentIDs() throws {
        let definitionID = try #require(ItemDefinitionID("small-chair"))
        let interactionID = try #require(InteractionDefinitionID("sit-and-read"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Sit and read",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 2)
            ],
            motiveEffects: [
                MotiveSignal(motiveType: .fun, strengthPerSecond: 1),
                MotiveSignal(motiveType: .energy, strengthPerSecond: -0.25),
            ],
            durationSeconds: 10
        )
        let definition = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Small Chair", itemTypes: .chair),
            signals: [],
            interactions: [interaction]
        )
        let catalog = try ItemDefinitionCatalog(definitions: [definition])
        let firstInstance = PlacedItem(
            id: try #require(ItemInstanceID("living-room-chair")),
            definitionID: definitionID,
            position: GridPosition(x: 2, y: 1)
        )
        let secondInstance = PlacedItem(
            id: try #require(ItemInstanceID("bedroom-chair")),
            definitionID: definitionID,
            position: GridPosition(x: 4, y: 3)
        )

        #expect(catalog.definition(for: firstInstance.definitionID) == definition)
        let firstOffers = try catalog.interactionOffers(for: firstInstance)
        let secondOffers = try catalog.interactionOffers(for: secondInstance)
        #expect(firstOffers.count == 1)
        #expect(firstOffers[0].itemInstanceID == firstInstance.id)
        #expect(firstOffers[0].itemDefinitionID == definitionID)
        #expect(firstOffers[0].interactionDefinitionID == interactionID)
        #expect(firstOffers[0].name == interaction.name)
        #expect(firstOffers[0].advertisedBenefits == interaction.advertisedBenefits)
        #expect(firstOffers[0].motiveEffects == interaction.motiveEffects)
        #expect(firstOffers[0].durationSeconds == interaction.durationSeconds)
        #expect(secondOffers[0].itemInstanceID == secondInstance.id)
        #expect(firstInstance.definitionID == secondInstance.definitionID)
        #expect(firstInstance.id != secondInstance.id)
        #expect(firstInstance.position != secondInstance.position)
        #expect(definition.interactionCapacity == 1)
        #expect(catalog.definitions == [definition])
    }

    @Test func itemDefinitionsRejectNonpositiveInteractionCapacity() throws {
        let definitionID = try #require(ItemDefinitionID("invalid-capacity"))

        #expect(throws: ItemDefinitionError.invalidInteractionCapacity) {
            try ItemDefinition(
                id: definitionID,
                identity: ItemIdentity(name: "Item", itemTypes: .chair),
                signals: [],
                interactionCapacity: 0
            )
        }
    }

    @Test func interactionDefinitionIDsAreNonemptyAndCodableAsStrings() throws {
        #expect(InteractionDefinitionID("") == nil)

        let definitionID = try #require(InteractionDefinitionID("wash-hands"))
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        #expect(
            try decoder.decode(InteractionDefinitionID.self, from: encoder.encode(definitionID))
                == definitionID
        )
    }

    @Test func identifiersEncodeAsBareStringsAndRejectEmptyJSON() throws {
        let encoded = try JSONEncoder().encode(#require(BuffID("fulfilled")))

        #expect(String(decoding: encoded, as: UTF8.self) == #""fulfilled""#)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(LotID.self, from: Data(#""""#.utf8))
        }
    }

    @Test func identifierTypesRejectEmptyValuesAndEncodeAsStrings() throws {
        #expect(ItemDefinitionID("") == nil)
        #expect(ItemInstanceID("") == nil)
        #expect(SimID("") == nil)
        #expect(HouseholdID("") == nil)
        #expect(LotID("") == nil)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        let definitionID = try #require(ItemDefinitionID("lamp"))
        let instanceID = try #require(ItemInstanceID("hall-lamp"))
        let simID = try #require(SimID("sim-1"))
        let householdID = try #require(HouseholdID("household-1"))
        let lotID = try #require(LotID("lot-1"))

        #expect(
            try decoder.decode(ItemDefinitionID.self, from: encoder.encode(definitionID))
                == definitionID
        )
        #expect(
            try decoder.decode(ItemInstanceID.self, from: encoder.encode(instanceID))
                == instanceID
        )
        #expect(try decoder.decode(SimID.self, from: encoder.encode(simID)) == simID)
        #expect(
            try decoder.decode(HouseholdID.self, from: encoder.encode(householdID))
                == householdID
        )
        #expect(try decoder.decode(LotID.self, from: encoder.encode(lotID)) == lotID)
        #expect(
            try decoder.decode(ItemDefinitionID.self, from: Data("\"lamp\"".utf8))
                == definitionID
        )
        #expect(throws: DecodingError.self) {
            try decoder.decode(ItemInstanceID.self, from: Data("\"\"".utf8))
        }
        #expect(throws: DecodingError.self) {
            try decoder.decode(SimID.self, from: Data("\"\"".utf8))
        }
        #expect(throws: DecodingError.self) {
            try decoder.decode(HouseholdID.self, from: Data("\"\"".utf8))
        }
        #expect(throws: DecodingError.self) {
            try decoder.decode(LotID.self, from: Data("\"\"".utf8))
        }
    }

    @Test func simulationStateIndexesEntitiesAndAllowsHouseholdMembersOnDifferentLots() throws {
        let firstSimID = try #require(SimID("sim-1"))
        let secondSimID = try #require(SimID("sim-2"))
        let householdID = try #require(HouseholdID("family"))
        let firstLotID = try #require(LotID("home"))
        let secondLotID = try #require(LotID("park"))
        let firstLot = try LotState(
            id: firstLotID,
            bounds: GridSize(width: 4, height: 3),
            placedItems: []
        )
        let secondLot = try LotState(
            id: secondLotID,
            bounds: GridSize(width: 2, height: 2),
            placedItems: []
        )
        let firstSim = SimStateData(
            id: firstSimID,
            motives: try makeMotiveLevels([.hunger: 25]),
            posture: .sitting,
            currentLotID: firstLotID,
            position: GridPosition(x: 0, y: 0)
        )
        let secondSim = SimStateData(
            id: secondSimID,
            motives: try makeMotiveLevels([.fun: 75]),
            posture: .standing,
            currentLotID: secondLotID,
            position: GridPosition(x: 1, y: 1)
        )
        let household = try HouseholdState(
            id: householdID,
            memberIDs: [firstSimID, secondSimID]
        )

        let state = try SimulationState(
            sims: [firstSim, secondSim],
            households: [household],
            lots: [firstLot, secondLot]
        )

        #expect(state.sim(for: firstSimID) == firstSim)
        #expect(state.household(for: householdID) == household)
        #expect(state.lot(for: secondLotID) == secondLot)
        #expect(state.sims.count == 2)
        #expect(state.households.count == 1)
        #expect(state.lots.count == 2)
    }

    @Test func directedRelationshipsAreValidatedAndDefaultToNoStoredPair() throws {
        let firstSimID = try #require(SimID("sim-1"))
        let secondSimID = try #require(SimID("sim-2"))
        let unknownSimID = try #require(SimID("sim-3"))
        let firstSim = SimStateData(
            id: firstSimID,
            motives: try makeMotiveLevels(),
            posture: .standing
        )
        let secondSim = SimStateData(
            id: secondSimID,
            motives: try makeMotiveLevels(),
            posture: .standing
        )
        let relationship = try SimRelationship(from: firstSimID, to: secondSimID, value: 80)
        let state = try SimulationState(
            sims: [firstSim, secondSim],
            households: [],
            lots: [],
            relationships: [relationship]
        )

        #expect(state.relationship(from: firstSimID, to: secondSimID) == 80)
        #expect(state.relationship(from: secondSimID, to: firstSimID) == nil)
        #expect(state.relationships == [relationship])
        #expect(throws: SimulationStateError.missingRelationshipSim(unknownSimID)) {
            try SimulationState(
                sims: [firstSim, secondSim],
                households: [],
                lots: [],
                relationships: [
                    try SimRelationship(from: firstSimID, to: unknownSimID, value: 50)
                ]
            )
        }
        #expect(
            throws: SimulationStateError.duplicateRelationship(
                from: firstSimID,
                to: secondSimID
            )
        ) {
            try SimulationState(
                sims: [firstSim, secondSim],
                households: [],
                lots: [],
                relationships: [relationship, relationship]
            )
        }
        #expect(throws: SimRelationshipError.sameSim) {
            try SimRelationship(from: firstSimID, to: firstSimID, value: 50)
        }
        #expect(throws: SimRelationshipError.invalidValue) {
            try SimRelationship(from: firstSimID, to: secondSimID, value: .infinity)
        }
    }

    @Test func simulationSnapshotOrdersTopLevelEntitiesByStableID() throws {
        let firstSim = SimStateData(
            id: try #require(SimID("z-sim")),
            motives: try makeMotiveLevels(),
            posture: .standing
        )
        let secondSim = SimStateData(
            id: try #require(SimID("a-sim")),
            motives: try makeMotiveLevels(),
            posture: .sitting
        )
        let firstHousehold = try HouseholdState(
            id: #require(HouseholdID("z-household")),
            memberIDs: []
        )
        let secondHousehold = try HouseholdState(
            id: #require(HouseholdID("a-household")),
            memberIDs: []
        )
        let firstLot = try LotState(
            id: #require(LotID("z-lot")),
            bounds: GridSize(width: 1, height: 1),
            placedItems: []
        )
        let secondLot = try LotState(
            id: #require(LotID("a-lot")),
            bounds: GridSize(width: 1, height: 1),
            placedItems: []
        )
        let state = try SimulationState(
            sims: [firstSim, secondSim],
            households: [firstHousehold, secondHousehold],
            lots: [firstLot, secondLot]
        )

        let snapshot = SimulationSnapshot(state: state)

        #expect(snapshot.sims.map(\.id.rawValue) == ["a-sim", "z-sim"])
        #expect(snapshot.households.map(\.id.rawValue) == ["a-household", "z-household"])
        #expect(snapshot.lots.map(\.id.rawValue) == ["a-lot", "z-lot"])
    }

    @Test func simulationStepResultPreservesStructuredEventsInEmissionOrder() throws {
        let simID = try #require(SimID("sim"))
        let firstLotID = try #require(LotID("home"))
        let secondLotID = try #require(LotID("park"))
        let lot = try LotState(
            id: firstLotID,
            bounds: GridSize(width: 1, height: 1),
            placedItems: []
        )
        let sim = SimStateData(
            id: simID,
            motives: try makeMotiveLevels(),
            posture: .standing,
            currentLotID: firstLotID,
            position: GridPosition(x: 0, y: 0)
        )
        let state = try SimulationState(sims: [sim], households: [], lots: [lot])
        let snapshot = SimulationSnapshot(state: state)
        let action = InteractionActionSystem.start(try makeOffer(), initiatedBy: .autonomy)
        let events: [SimulationEvent] = [
            .motivesChanged(simID: simID, motives: sim.motives),
            .actionChanged(simID: simID, action: action),
            .currentLotChanged(simID: simID, from: firstLotID, to: secondLotID),
        ]

        let result = SimulationStepResult(snapshot: snapshot, events: events)
        let emptyResult = SimulationStepResult(snapshot: snapshot)

        #expect(result.snapshot == snapshot)
        #expect(result.events == events)
        #expect(emptyResult.events.isEmpty)
    }

    @Test func simulationStateRejectsMissingAndDuplicateReferences() throws {
        let simID = try #require(SimID("sim"))
        let householdID = try #require(HouseholdID("household"))
        let missingLotID = try #require(LotID("missing-lot"))
        let lotID = try #require(LotID("lot"))
        let sim = SimStateData(
            id: simID,
            motives: try makeMotiveLevels(),
            posture: .standing,
            currentLotID: missingLotID
        )

        #expect(
            throws: SimulationStateError.missingCurrentLot(
                simID: simID,
                lotID: missingLotID
            )
        ) {
            try SimulationState(sims: [sim], households: [], lots: [])
        }

        let validLot = try LotState(
            id: lotID,
            bounds: GridSize(width: 1, height: 1),
            placedItems: []
        )
        let missingMember = try HouseholdState(
            id: householdID,
            memberIDs: [try #require(SimID("unknown"))]
        )
        let simAtValidLot = SimStateData(
            id: simID,
            motives: try makeMotiveLevels(),
            posture: .standing,
            currentLotID: lotID,
            position: GridPosition(x: 0, y: 0)
        )
        #expect(
            throws: SimulationStateError.missingHouseholdMember(
                householdID: householdID,
                simID: try #require(SimID("unknown"))
            )
        ) {
            try SimulationState(
                sims: [simAtValidLot],
                households: [missingMember],
                lots: [validLot]
            )
        }

        let otherHouseholdID = try #require(HouseholdID("other-household"))
        let firstMembership = try HouseholdState(id: householdID, memberIDs: [simID])
        let secondMembership = try HouseholdState(id: otherHouseholdID, memberIDs: [simID])
        let simAtLot = SimStateData(
            id: simID,
            motives: try makeMotiveLevels(),
            posture: .standing,
            currentLotID: lotID,
            position: GridPosition(x: 0, y: 0)
        )
        #expect(throws: SimulationStateError.simInMultipleHouseholds(simID)) {
            try SimulationState(
                sims: [simAtLot],
                households: [firstMembership, secondMembership],
                lots: [validLot]
            )
        }
    }

    @Test func lotStateValidatesGridBoundsAndUniqueItemIDs() throws {
        let lotID = try #require(LotID("lot"))
        let definitionID = try #require(ItemDefinitionID("chair"))
        let itemID = try #require(ItemInstanceID("chair-1"))
        let item = PlacedItem(
            id: itemID,
            definitionID: definitionID,
            position: GridPosition(x: 1, y: 0)
        )

        #expect(throws: LotStateError.invalidBounds) {
            try LotState(id: lotID, bounds: GridSize(width: 0, height: 2), placedItems: [])
        }
        #expect(throws: LotStateError.itemOutsideBounds(itemID)) {
            try LotState(
                id: lotID,
                bounds: GridSize(width: 1, height: 1),
                placedItems: [item]
            )
        }
        #expect(throws: LotStateError.duplicateItemID(itemID)) {
            try LotState(
                id: lotID,
                bounds: GridSize(width: 2, height: 1),
                placedItems: [item, item]
            )
        }

        let secondLot = try LotState(
            id: try #require(LotID("second-lot")),
            bounds: GridSize(width: 2, height: 1),
            placedItems: [item]
        )
        let firstLot = try LotState(
            id: lotID,
            bounds: GridSize(width: 2, height: 1),
            placedItems: [item]
        )
        #expect(throws: SimulationStateError.duplicatePlacedItemID(itemID)) {
            try SimulationState(sims: [], households: [], lots: [firstLot, secondLot])
        }
    }

    @Test func simulationEntitiesRejectDuplicateIDsAndHouseholdMembers() throws {
        let simID = try #require(SimID("duplicate-sim"))
        let householdID = try #require(HouseholdID("duplicate-household"))
        let lotID = try #require(LotID("duplicate-lot"))
        let motives = try makeMotiveLevels()
        let sim = SimStateData(id: simID, motives: motives, posture: .standing)
        let emptyHousehold = try HouseholdState(id: householdID, memberIDs: [])
        let emptyLot = try LotState(
            id: lotID,
            bounds: GridSize(width: 1, height: 1),
            placedItems: []
        )

        #expect(throws: SimulationStateError.duplicateSimID(simID)) {
            try SimulationState(sims: [sim, sim], households: [], lots: [])
        }
        #expect(throws: SimulationStateError.duplicateHouseholdID(householdID)) {
            try SimulationState(
                sims: [],
                households: [emptyHousehold, emptyHousehold],
                lots: []
            )
        }
        #expect(throws: SimulationStateError.duplicateLotID(lotID)) {
            try SimulationState(sims: [], households: [], lots: [emptyLot, emptyLot])
        }
        #expect(
            throws: HouseholdStateError.duplicateMember(
                householdID: householdID,
                simID: simID
            )
        ) {
            try HouseholdState(id: householdID, memberIDs: [simID, simID])
        }
    }

    @Test func simulationStateValidatesSimPositionsAndUniqueOccupancy() throws {
        let lotID = try #require(LotID("position-lot"))
        let lot = try LotState(
            id: lotID,
            bounds: GridSize(width: 2, height: 1),
            placedItems: []
        )
        let firstSimID = try #require(SimID("first"))
        let secondSimID = try #require(SimID("second"))
        let motives = try makeMotiveLevels()

        #expect(throws: SimulationStateError.missingCurrentPosition(firstSimID)) {
            try SimulationState(
                sims: [
                    SimStateData(
                        id: firstSimID,
                        motives: motives,
                        posture: .standing,
                        currentLotID: lotID
                    )
                ],
                households: [],
                lots: [lot]
            )
        }
        #expect(throws: SimulationStateError.positionWithoutCurrentLot(firstSimID)) {
            try SimulationState(
                sims: [
                    SimStateData(
                        id: firstSimID,
                        motives: motives,
                        posture: .standing,
                        position: GridPosition(x: 0, y: 0)
                    )
                ],
                households: [],
                lots: [lot]
            )
        }
        #expect(
            throws: SimulationStateError.positionOutsideCurrentLot(
                simID: firstSimID,
                lotID: lotID
            )
        ) {
            try SimulationState(
                sims: [
                    SimStateData(
                        id: firstSimID,
                        motives: motives,
                        posture: .standing,
                        currentLotID: lotID,
                        position: GridPosition(x: 2, y: 0)
                    )
                ],
                households: [],
                lots: [lot]
            )
        }
        #expect(
            throws: SimulationStateError.duplicateSimPosition(
                lotID: lotID,
                position: GridPosition(x: 0, y: 0)
            )
        ) {
            try SimulationState(
                sims: [
                    SimStateData(
                        id: firstSimID,
                        motives: motives,
                        posture: .standing,
                        currentLotID: lotID,
                        position: GridPosition(x: 0, y: 0)
                    ),
                    SimStateData(
                        id: secondSimID,
                        motives: motives,
                        posture: .standing,
                        currentLotID: lotID,
                        position: GridPosition(x: 0, y: 0)
                    ),
                ],
                households: [],
                lots: [lot]
            )
        }
    }

    @Test func standardSimulationPhaseOrderMatchesTheDeclaredWriteSequence() {
        #expect(
            SimulationPhasePlan.standardOrder == [
                .commands,
                .motiveDecay,
                .buffs,
                .offerGeneration,
                .eligibility,
                .autonomousDecision,
                .movement,
                .actionExecution,
                .events,
            ])
    }

    @Test func interactionRoutingAvoidsBlockedAndOccupiedPositions() {
        let bounds = GridSize(width: 5, height: 5)
        let origin = GridPosition(x: 0, y: 2)
        let itemPosition = GridPosition(x: 2, y: 2)
        let occupied = Set([GridPosition(x: 1, y: 2)])
        var position = origin

        for _ in 0..<20 {
            let step = InteractionRoutingSystem.nextStep(
                from: position,
                towardItemAt: itemPosition,
                blocked: [GridPosition(x: 2, y: 1)],
                occupied: occupied,
                bounds: bounds
            )
            switch step {
            case .arrived:
                #expect(position.distance(to: itemPosition) == 1)
                #expect(!occupied.contains(position))
                #expect(position != GridPosition(x: 2, y: 1))
                return
            case .move(to: let nextPosition):
                #expect(position.distance(to: nextPosition) == 1)
                #expect(!occupied.contains(nextPosition))
                #expect(nextPosition != GridPosition(x: 2, y: 1))
                position = nextPosition
            case .unreachable:
                Issue.record("Expected a route to a free approach tile.")
                return
            }
        }
        Issue.record("Routing did not reach an approach tile within the grid.")
    }

    @Test func interactionRoutingReportsNoFreeApproachTile() {
        let itemPosition = GridPosition(x: 1, y: 1)
        let occupied = Set(itemPosition.orthogonalNeighbors)

        #expect(
            InteractionRoutingSystem.nextStep(
                from: GridPosition(x: 0, y: 0),
                towardItemAt: itemPosition,
                blocked: [],
                occupied: occupied,
                bounds: GridSize(width: 3, height: 3)
            ) == .unreachable
        )
    }

    @Test func simulationSessionRoutesThenExecutesRequestedInteraction() throws {
        let simID = try #require(SimID("sim"))
        let lotID = try #require(LotID("home"))
        let itemDefinitionID = try #require(ItemDefinitionID("chair"))
        let itemInstanceID = try #require(ItemInstanceID("chair-1"))
        let interactionID = try #require(InteractionDefinitionID("sit"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Sit",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 2)
            ],
            motiveEffects: [
                MotiveSignal(motiveType: .fun, strengthPerSecond: 2)
            ],
            durationSeconds: 2
        )
        let definition = try ItemDefinition(
            id: itemDefinitionID,
            identity: ItemIdentity(name: "Chair", itemTypes: .chair),
            signals: [],
            interactions: [interaction]
        )
        let itemCatalog = try ItemDefinitionCatalog(definitions: [definition])
        let item = PlacedItem(
            id: itemInstanceID,
            definitionID: itemDefinitionID,
            position: GridPosition(x: 3, y: 1)
        )
        let lot = try LotState(
            id: lotID,
            bounds: GridSize(width: 5, height: 3),
            placedItems: [item]
        )
        let sim = SimStateData(
            id: simID,
            motives: try makeMotiveLevels([.fun: 50]),
            posture: .standing,
            currentLotID: lotID,
            position: GridPosition(x: 0, y: 1)
        )
        let state = try SimulationState(sims: [sim], households: [], lots: [lot])
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: itemCatalog,
            motiveDecayRates: decayRates
        )

        let approachResult = try session.step(
            bySeconds: 1,
            commands: [
                .startInteraction(
                    simID: simID,
                    itemInstanceID: itemInstanceID,
                    interactionDefinitionID: interactionID
                )
            ]
        )
        let approachingSim = try #require(session.state.sim(for: simID))
        #expect(approachingSim.position == GridPosition(x: 1, y: 1))
        #expect(approachingSim.activeAction?.elapsedSeconds == 0)
        #expect(approachingSim.motives.level(for: .fun) == 50)
        #expect(
            approachResult.events.contains(
                .positionChanged(
                    simID: simID,
                    from: GridPosition(x: 0, y: 1),
                    to: GridPosition(x: 1, y: 1)
                )
            ))

        let completionResult = try session.step(bySeconds: 5)
        let completedSim = try #require(session.state.sim(for: simID))
        #expect(completedSim.position == GridPosition(x: 2, y: 1))
        #expect(completedSim.activeAction == nil)
        #expect(completedSim.motives.level(for: .fun) == 54)
        #expect(
            completionResult.events.contains {
                if case .actionChanged(simID: simID, action: let action) = $0 {
                    return action.status == .completed
                }
                return false
            })
    }

    @Test func simulationSessionWaitsWhenSimsBlockEveryApproachTile() throws {
        let lotID = try #require(LotID("crowded-lot"))
        let itemDefinitionID = try #require(ItemDefinitionID("chair"))
        let itemInstanceID = try #require(ItemInstanceID("chair-1"))
        let interactionID = try #require(InteractionDefinitionID("sit"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Sit",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 1)
            ],
            motiveEffects: [],
            durationSeconds: 5
        )
        let definition = try ItemDefinition(
            id: itemDefinitionID,
            identity: ItemIdentity(name: "Chair", itemTypes: .chair),
            signals: [],
            interactions: [interaction]
        )
        let catalog = try ItemDefinitionCatalog(definitions: [definition])
        let item = PlacedItem(
            id: itemInstanceID,
            definitionID: itemDefinitionID,
            position: GridPosition(x: 2, y: 1)
        )
        let lot = try LotState(
            id: lotID,
            bounds: GridSize(width: 5, height: 4),
            placedItems: [item]
        )
        let occupiedPositions = [
            GridPosition(x: 1, y: 1),
            GridPosition(x: 3, y: 1),
            GridPosition(x: 2, y: 0),
            GridPosition(x: 2, y: 2),
        ]
        let blockingSims = try occupiedPositions.enumerated().map { index, position in
            SimStateData(
                id: try #require(SimID("blocker-\(index)")),
                motives: try makeMotiveLevels([.fun: 100]),
                posture: .standing,
                currentLotID: lotID,
                position: position
            )
        }

        let targetSimID = try #require(SimID("target"))
        let targetSim = SimStateData(
            id: targetSimID,
            motives: try makeMotiveLevels([.fun: 0]),
            posture: .standing,
            currentLotID: lotID,
            position: GridPosition(x: 0, y: 0)
        )
        let state = try SimulationState(
            sims: blockingSims + [targetSim],
            households: [],
            lots: [lot]
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: catalog,
            motiveDecayRates: decayRates
        )

        _ = try session.step(
            bySeconds: 1,
            commands: [
                .startInteraction(
                    simID: targetSimID,
                    itemInstanceID: itemInstanceID,
                    interactionDefinitionID: interactionID
                )
            ]
        )

        let waitingSim = try #require(session.state.sim(for: targetSimID))
        #expect(waitingSim.position == GridPosition(x: 0, y: 0))
        #expect(waitingSim.activeAction?.status == .running)
        #expect(waitingSim.activeAction?.elapsedSeconds == 0)
    }

    @Test func socialActionsRouteAndScaleEffectsByEachDirectedRelationship() throws {
        let lotID = try #require(LotID("social-lot"))
        let actorID = try #require(SimID("bob"))
        let targetID = try #require(SimID("betty"))
        let interactionID = try #require(InteractionDefinitionID("chat"))
        let definitionID = try #require(ItemDefinitionID("social"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Chat",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .social, expectedStrengthPerSecond: 4)
            ],
            motiveEffects: [
                MotiveSignal(motiveType: .social, strengthPerSecond: 4)
            ],
            durationSeconds: 2
        )
        let socialDefinition = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Sim", itemTypes: .sim),
            signals: [],
            interactions: [interaction]
        )
        let state = try SimulationState(
            sims: [
                SimStateData(
                    id: actorID,
                    motives: try makeMotiveLevels([.social: 50]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 0, y: 1)
                ),
                SimStateData(
                    id: targetID,
                    motives: try makeMotiveLevels([.social: 50]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 2, y: 1)
                ),
            ],
            households: [],
            lots: [try LotState(id: lotID, bounds: GridSize(width: 4, height: 3), placedItems: [])]
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: ItemDefinitionCatalog(definitions: []),
            motiveDecayRates: decayRates,
            simInteractionDefinitions: [socialDefinition]
        )

        let firstStep = try session.step(
            bySeconds: 1,
            commands: [
                .setRelationship(try SimRelationship(from: actorID, to: targetID, value: 25)),
                .setRelationship(try SimRelationship(from: targetID, to: actorID, value: 75)),
                .startSimInteraction(
                    simID: actorID,
                    targetSimID: targetID,
                    interactionDefinitionID: interactionID
                ),
            ]
        )
        let actorAfterFirstStep = try #require(session.state.sim(for: actorID))
        let targetAfterFirstStep = try #require(session.state.sim(for: targetID))
        #expect(actorAfterFirstStep.position == GridPosition(x: 1, y: 1))
        #expect(actorAfterFirstStep.activeAction?.elapsedSeconds == 1)
        #expect(actorAfterFirstStep.motives.level(for: .social) == 51)
        #expect(targetAfterFirstStep.position == GridPosition(x: 2, y: 1))
        #expect(targetAfterFirstStep.activeAction == nil)
        #expect(targetAfterFirstStep.motives.level(for: .social) == 53)
        #expect(firstStep.snapshot.relationships.count == 2)
        #expect(
            firstStep.events.contains {
                if case .relationshipChanged(
                    from: actorID, to: targetID, previous: nil, current: 25) = $0
                {
                    return true
                }
                return false
            })

        let completion = try session.step(bySeconds: 1)
        #expect(session.state.sim(for: actorID)?.activeAction == nil)
        #expect(session.state.sim(for: actorID)?.motives.level(for: .social) == 52)
        #expect(session.state.sim(for: targetID)?.motives.level(for: .social) == 56)
        #expect(
            completion.events.contains {
                if case .actionChanged(simID: actorID, action: let action) = $0 {
                    return action.status == .completed
                }
                return false
            })

        let beforeInvalidUpdate = session.state
        let unknownSimID = try #require(SimID("missing"))
        #expect(throws: SimulationSessionError.missingSim(unknownSimID)) {
            try session.step(
                bySeconds: 0,
                commands: [
                    .setRelationship(
                        try SimRelationship(from: actorID, to: unknownSimID, value: 80)
                    )
                ]
            )
        }
        #expect(session.state == beforeInvalidUpdate)
    }

    @Test func startingTwoSocialActionsForOneTargetRollsBackTheStep() throws {
        let lotID = try #require(LotID("social-lot"))
        let actorID = try #require(SimID("alice"))
        let secondActorID = try #require(SimID("bob"))
        let targetID = try #require(SimID("betty"))
        let interactionID = try #require(InteractionDefinitionID("chat"))
        let definitionID = try #require(ItemDefinitionID("social"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Chat",
            advertisedBenefits: [],
            motiveEffects: [],
            durationSeconds: 5
        )
        let socialDefinition = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Sim", itemTypes: .sim),
            signals: [],
            interactions: [interaction]
        )
        let sims = try [
            SimStateData(
                id: actorID,
                motives: makeMotiveLevels(),
                posture: .standing,
                currentLotID: lotID,
                position: GridPosition(x: 0, y: 0)
            ),
            SimStateData(
                id: secondActorID,
                motives: makeMotiveLevels(),
                posture: .standing,
                currentLotID: lotID,
                position: GridPosition(x: 4, y: 0)
            ),
            SimStateData(
                id: targetID,
                motives: makeMotiveLevels(),
                posture: .standing,
                currentLotID: lotID,
                position: GridPosition(x: 2, y: 2)
            ),
        ]
        let state = try SimulationState(
            sims: sims,
            households: [],
            lots: [try LotState(id: lotID, bounds: GridSize(width: 5, height: 4), placedItems: [])]
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: ItemDefinitionCatalog(definitions: []),
            motiveDecayRates: decayRates,
            simInteractionDefinitions: [socialDefinition]
        )

        let before = session.state
        #expect(
            throws: SimulationSessionError.simInteractionIneligible(
                actor: secondActorID,
                target: targetID,
                reasons: [.simTargetUnavailable]
            )
        ) {
            try session.step(
                bySeconds: 1,
                commands: [
                    .startSimInteraction(
                        simID: actorID,
                        targetSimID: targetID,
                        interactionDefinitionID: interactionID
                    ),
                    .startSimInteraction(
                        simID: secondActorID,
                        targetSimID: targetID,
                        interactionDefinitionID: interactionID
                    ),
                ]
            )
        }
        #expect(session.state == before)
    }

    @Test func socialAutonomyChoosesTargetUsingTheActorsDirectedRelationshipValue() throws {
        let lotID = try #require(LotID("social-lot"))
        let firstSimID = try #require(SimID("alice"))
        let secondSimID = try #require(SimID("betty"))
        let thirdSimID = try #require(SimID("carol"))
        let interactionID = try #require(InteractionDefinitionID("chat"))
        let definitionID = try #require(ItemDefinitionID("social"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Chat",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .social, expectedStrengthPerSecond: 2)
            ],
            motiveEffects: [],
            durationSeconds: 5
        )
        let socialDefinition = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Sim", itemTypes: .sim),
            signals: [],
            interactions: [interaction]
        )
        let state = try SimulationState(
            sims: [
                SimStateData(
                    id: firstSimID,
                    motives: try makeMotiveLevels([.social: 0]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 0, y: 0)
                ),
                SimStateData(
                    id: secondSimID,
                    motives: try makeMotiveLevels([.social: 0]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 1, y: 0)
                ),
                SimStateData(
                    id: thirdSimID,
                    motives: try makeMotiveLevels([.social: 0]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 2, y: 0)
                ),
            ],
            households: [],
            lots: [try LotState(id: lotID, bounds: GridSize(width: 4, height: 3), placedItems: [])],
            relationships: [
                try SimRelationship(from: firstSimID, to: secondSimID, value: 0),
                try SimRelationship(from: firstSimID, to: thirdSimID, value: 100),
            ]
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: ItemDefinitionCatalog(definitions: []),
            motiveDecayRates: decayRates,
            simInteractionDefinitions: [socialDefinition]
        )

        _ = try session.step(bySeconds: 0)

        #expect(
            session.state.sim(for: firstSimID)?.activeAction?.offer.targetSimID == thirdSimID
        )
    }

    @Test func cancelingASocialActionReleasesItsTargetForAutonomy() throws {
        let lotID = try #require(LotID("social-lot"))
        let actorID = try #require(SimID("alice"))
        let targetID = try #require(SimID("betty"))
        let interactionID = try #require(InteractionDefinitionID("chat"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Chat",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .social, expectedStrengthPerSecond: 2)
            ],
            motiveEffects: [],
            durationSeconds: 5
        )
        let socialDefinition = try ItemDefinition(
            id: #require(ItemDefinitionID("social")),
            identity: ItemIdentity(name: "Sim", itemTypes: .sim),
            signals: [],
            interactions: [interaction]
        )
        let state = try SimulationState(
            sims: [
                SimStateData(
                    id: actorID,
                    motives: try makeMotiveLevels([.social: 0]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 0, y: 0)
                ),
                SimStateData(
                    id: targetID,
                    motives: try makeMotiveLevels([.social: 0]),
                    posture: .standing,
                    currentLotID: lotID,
                    position: GridPosition(x: 1, y: 0)
                ),
            ],
            households: [],
            lots: [try LotState(id: lotID, bounds: GridSize(width: 4, height: 3), placedItems: [])]
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: ItemDefinitionCatalog(definitions: []),
            motiveDecayRates: decayRates,
            simInteractionDefinitions: [socialDefinition]
        )

        _ = try session.step(
            bySeconds: 0,
            commands: [
                .startSimInteraction(
                    simID: actorID,
                    targetSimID: targetID,
                    interactionDefinitionID: interactionID
                )
            ]
        )
        #expect(session.state.sim(for: actorID)?.activeAction?.status == .running)
        #expect(session.state.sim(for: targetID)?.activeAction == nil)

        _ = try session.step(bySeconds: 0, commands: [.cancelInteraction(simID: actorID)])

        #expect(session.state.sim(for: actorID)?.activeAction == nil)
        #expect(session.state.sim(for: targetID)?.activeAction?.initiator == .autonomy)
        #expect(session.state.sim(for: targetID)?.activeAction?.offer.targetSimID == actorID)
    }

    @Test func simulationSessionReservesItemCapacityAndRollsBackInvalidCommands() throws {
        let firstSimID = try #require(SimID("a-sim"))
        let secondSimID = try #require(SimID("b-sim"))
        let lotID = try #require(LotID("lot"))
        let itemDefinitionID = try #require(ItemDefinitionID("toilet"))
        let itemInstanceID = try #require(ItemInstanceID("toilet-1"))
        let interactionID = try #require(InteractionDefinitionID("use"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Use",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .bladder, expectedStrengthPerSecond: 2)
            ],
            motiveEffects: [
                MotiveSignal(motiveType: .bladder, strengthPerSecond: 1)
            ],
            durationSeconds: 10
        )
        let definition = try ItemDefinition(
            id: itemDefinitionID,
            identity: ItemIdentity(name: "Toilet", itemTypes: .toilet),
            signals: [],
            interactions: [interaction],
            interactionCapacity: 1
        )
        let catalog = try ItemDefinitionCatalog(definitions: [definition])
        let item = PlacedItem(
            id: itemInstanceID,
            definitionID: itemDefinitionID,
            position: GridPosition(x: 2, y: 1)
        )
        let lot = try LotState(
            id: lotID,
            bounds: GridSize(width: 4, height: 3),
            placedItems: [item]
        )
        let firstSim = SimStateData(
            id: firstSimID,
            motives: try makeMotiveLevels([.bladder: 10]),
            posture: .standing,
            currentLotID: lotID,
            position: GridPosition(x: 0, y: 1)
        )
        let secondSim = SimStateData(
            id: secondSimID,
            motives: try makeMotiveLevels([.bladder: 10]),
            posture: .standing,
            currentLotID: lotID,
            position: GridPosition(x: 0, y: 2)
        )
        let state = try SimulationState(
            sims: [firstSim, secondSim],
            households: [],
            lots: [lot]
        )
        let decayRates = try MotiveDecayRates(
            ratesPerSecond: Dictionary(
                uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }
            )
        )
        var session = try SimulationSession(
            state: state,
            itemCatalog: catalog,
            motiveDecayRates: decayRates
        )

        _ = try session.step(bySeconds: 1)
        #expect(session.state.sim(for: firstSimID)?.activeAction != nil)
        #expect(session.state.sim(for: secondSimID)?.activeAction == nil)

        let cancellation = try session.step(
            bySeconds: 1,
            commands: [.cancelInteraction(simID: firstSimID)]
        )
        #expect(session.state.sim(for: firstSimID)?.activeAction == nil)
        #expect(
            session.state.sim(for: secondSimID)?.activeAction?.initiator == .autonomy
        )
        #expect(
            cancellation.events.contains {
                if case .actionChanged(simID: firstSimID, action: let action) = $0 {
                    return action.status == .interrupted(.cancelled)
                }
                return false
            })

        let beforeInvalidCommand = session.state
        #expect(throws: SimulationSessionError.noActiveInteraction(firstSimID)) {
            try session.step(
                bySeconds: 1,
                commands: [.cancelInteraction(simID: firstSimID)]
            )
        }
        #expect(session.state == beforeInvalidCommand)
    }

    @Test func catalogRejectsDuplicateDefinitionIDs() throws {
        let definitionID = try #require(ItemDefinitionID("chair"))
        let first = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Chair A", itemTypes: .chair),
            signals: []
        )
        let duplicate = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Chair B", itemTypes: .chair),
            signals: []
        )

        #expect(throws: ItemDefinitionCatalogError.self) {
            try ItemDefinitionCatalog(definitions: [first, duplicate])
        }
    }

    @Test func catalogRejectsDuplicateInteractionIDsWithinADefinition() throws {
        let definitionID = try #require(ItemDefinitionID("bookcase"))
        let interactionID = try #require(InteractionDefinitionID("read"))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Read",
            advertisedBenefits: [],
            motiveEffects: [],
            durationSeconds: 10
        )
        let definition = try ItemDefinition(
            id: definitionID,
            identity: ItemIdentity(name: "Bookcase", itemTypes: .recreation),
            signals: [],
            interactions: [interaction, interaction]
        )

        #expect(throws: ItemDefinitionCatalogError.self) {
            try ItemDefinitionCatalog(definitions: [definition])
        }
    }

    @Test func interactionDefinitionsRejectInvalidContent() throws {
        let interactionID = try #require(InteractionDefinitionID("eat"))

        #expect(throws: InteractionDefinitionError.self) {
            try InteractionDefinition(
                id: interactionID,
                name: "",
                advertisedBenefits: [],
                motiveEffects: [],
                durationSeconds: 10
            )
        }
        #expect(throws: InteractionDefinitionError.self) {
            try InteractionDefinition(
                id: interactionID,
                name: "Eat",
                advertisedBenefits: [
                    MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: .infinity)
                ],
                motiveEffects: [],
                durationSeconds: 10
            )
        }
        #expect(throws: InteractionDefinitionError.self) {
            try InteractionDefinition(
                id: interactionID,
                name: "Eat",
                advertisedBenefits: [],
                motiveEffects: [
                    MotiveSignal(motiveType: .hunger, strengthPerSecond: .nan)
                ],
                durationSeconds: 10
            )
        }
        for invalidDuration in [0, -1, .infinity, .nan] {
            #expect(throws: InteractionDefinitionError.invalidDuration) {
                try InteractionDefinition(
                    id: interactionID,
                    name: "Eat",
                    advertisedBenefits: [],
                    motiveEffects: [],
                    durationSeconds: invalidDuration
                )
            }
        }
    }

    @Test func catalogReportsMissingItemDefinitionWhenBuildingOffers() throws {
        let definitionID = try #require(ItemDefinitionID("missing"))
        let placedItem = PlacedItem(
            id: try #require(ItemInstanceID("item-1")),
            definitionID: definitionID,
            position: GridPosition(x: 0, y: 0)
        )
        let catalog = try ItemDefinitionCatalog(definitions: [])

        #expect(throws: ItemDefinitionCatalogError.self) {
            try catalog.interactionOffers(for: placedItem)
        }
    }

    @Test func eligibilityAllowsAvailableActorAndItemAtCapacityBoundary() throws {
        let offer = try makeOffer(requiredPosture: .sitting)
        let actor = InteractionActorSnapshot(posture: .sitting, isAvailable: true)
        let item = try makeItemSnapshot(isAvailable: true, capacity: 2, occupancy: 1)

        let result = InteractionEligibilitySystem.evaluate(offer, actor: actor, item: item)

        #expect(result.isEligible)
        #expect(result.reasons.isEmpty)
    }

    @Test func eligibilityReportsEveryUnmetRequirementInStableOrder() throws {
        let offer = try makeOffer(requiredPosture: .sitting)
        let actor = InteractionActorSnapshot(posture: .standing, isAvailable: false)
        let item = try makeItemSnapshot(isAvailable: false, capacity: 2, occupancy: 2)

        let result = InteractionEligibilitySystem.evaluate(offer, actor: actor, item: item)

        #expect(!result.isEligible)
        #expect(
            result.reasons == [
                .actorUnavailable,
                .postureMismatch(required: .sitting, actual: .standing),
                .itemUnavailable,
                .itemAtCapacity(capacity: 2, occupancy: 2),
            ])
    }

    @Test func missingEligibilitySnapshotsAreReported() throws {
        let offer = try makeOffer(requiredPosture: nil)

        let result = InteractionEligibilitySystem.evaluate(offer, actor: nil, item: nil)

        #expect(result.reasons == [.missingActorSnapshot, .missingItemSnapshot])
    }

    @Test func zeroCapacityAndOverCapacityItemsAreUnavailable() throws {
        let offer = try makeOffer(requiredPosture: nil)
        let actor = InteractionActorSnapshot(posture: .standing, isAvailable: true)
        let zeroCapacity = try makeItemSnapshot(isAvailable: true, capacity: 0, occupancy: 0)
        let overCapacity = try makeItemSnapshot(isAvailable: true, capacity: 1, occupancy: 2)

        #expect(
            InteractionEligibilitySystem.evaluate(
                offer,
                actor: actor,
                item: zeroCapacity
            ).reasons == [.itemAtCapacity(capacity: 0, occupancy: 0)])
        #expect(
            InteractionEligibilitySystem.evaluate(
                offer,
                actor: actor,
                item: overCapacity
            ).reasons == [.itemAtCapacity(capacity: 1, occupancy: 2)])
    }

    @Test func itemEligibilitySnapshotsRejectNegativeCounts() throws {
        let itemInstanceID = try #require(ItemInstanceID("eligibility-instance"))

        #expect(throws: InteractionItemSnapshotError.self) {
            try InteractionItemSnapshot(
                itemInstanceID: itemInstanceID,
                isAvailable: true,
                capacity: -1,
                occupancy: 0
            )
        }
        #expect(throws: InteractionItemSnapshotError.self) {
            try InteractionItemSnapshot(
                itemInstanceID: itemInstanceID,
                isAvailable: true,
                capacity: 1,
                occupancy: -1
            )
        }
    }

    @Test func eligibilityRejectsSnapshotForDifferentItemInstance() throws {
        let offer = try makeOffer(requiredPosture: nil)
        let actor = InteractionActorSnapshot(posture: .standing, isAvailable: true)
        let differentItemID = try #require(ItemInstanceID("different-instance"))
        let item = try InteractionItemSnapshot(
            itemInstanceID: differentItemID,
            isAvailable: true,
            capacity: 1,
            occupancy: 0
        )
        let expectedItemID = try #require(ItemInstanceID("eligibility-instance"))

        let result = InteractionEligibilitySystem.evaluate(offer, actor: actor, item: item)

        #expect(
            result.reasons == [
                .itemSnapshotMismatch(
                    expected: expectedItemID,
                    actual: differentItemID
                )
            ])
    }

    @Test func autonomyScoresAdvertisedBenefitsByCurrentMotiveUrgency() throws {
        let offer = try makeOffer(
            advertisedBenefits: [
                MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: 2),
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 4),
                MotiveBenefit(motiveType: .energy, expectedStrengthPerSecond: -6),
            ]
        )
        let motives = try makeMotiveLevels([
            .hunger: 0,
            .fun: 50,
            .energy: 100,
        ])

        let ranking = try AutonomyScoringSystem.rank([offer], for: motives)
        let scoredOffer = try #require(ranking.rankedOffers.first)

        #expect(scoredOffer.score == 4)
        #expect(scoredOffer.contributions.map(\.motiveType) == [.hunger, .energy, .fun])
        #expect(scoredOffer.contributions.map(\.motiveLevel) == [0, 100, 50])
        #expect(scoredOffer.contributions.map(\.urgency) == [1, 0, 0.5])
        #expect(scoredOffer.contributions.map(\.advertisedStrengthPerSecond) == [2, -6, 4])
        #expect(scoredOffer.contributions.map(\.score) == [2, 0, 2])
        #expect(ranking.selectedOffer == scoredOffer)
    }

    @Test func autonomyRankingUsesStableIDsForTiesAndRejectsNonPositiveChoices() throws {
        let laterID = try makeOffer(
            interactionID: "z-interaction",
            itemInstanceID: "a-item",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 2)
            ]
        )
        let earlierID = try makeOffer(
            interactionID: "a-interaction",
            itemInstanceID: "a-item",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: 2)
            ]
        )
        let higherItemID = try makeOffer(
            interactionID: "a-interaction",
            itemInstanceID: "z-item",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 2)
            ]
        )
        let zeroScore = try makeOffer(
            interactionID: "zero-score",
            advertisedBenefits: []
        )
        let negativeScore = try makeOffer(
            interactionID: "negative-score",
            advertisedBenefits: [
                MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: -2)
            ]
        )
        let motives = try makeMotiveLevels([.fun: 50, .hunger: 50])

        let ranking = try AutonomyScoringSystem.rank(
            [laterID, higherItemID, negativeScore, zeroScore, earlierID],
            for: motives
        )

        #expect(
            ranking.rankedOffers.map(\.offer) == [
                earlierID,
                laterID,
                higherItemID,
                zeroScore,
                negativeScore,
            ])
        #expect(ranking.selectedOffer?.offer == earlierID)

        let noUsefulOffers = try AutonomyScoringSystem.rank(
            [zeroScore, negativeScore],
            for: motives
        )
        #expect(noUsefulOffers.selectedOffer == nil)
        #expect(try AutonomyScoringSystem.rank([], for: motives).selectedOffer == nil)
    }

    @Test func autonomyScoringReportsOverflowInsteadOfReturningInvalidScores() throws {
        let offer = try makeOffer(
            advertisedBenefits: [
                MotiveBenefit(
                    motiveType: .hunger,
                    expectedStrengthPerSecond: .greatestFiniteMagnitude
                ),
                MotiveBenefit(
                    motiveType: .hunger,
                    expectedStrengthPerSecond: .greatestFiniteMagnitude
                ),
            ]
        )
        let motives = try makeMotiveLevels([.hunger: 0])

        #expect(throws: AutonomyScoringError.self) {
            try AutonomyScoringSystem.rank([offer], for: motives)
        }
    }

    @Test func actionProgressAppliesEffectsAndCompletesAtConfiguredDuration() throws {
        let offer = try makeOffer(
            motiveEffects: [
                MotiveSignal(motiveType: .hunger, strengthPerSecond: 2),
                MotiveSignal(motiveType: .energy, strengthPerSecond: -1),
            ],
            durationSeconds: 10
        )
        let initialMotives = try makeMotiveLevels([.hunger: 50, .energy: 50])
        let started = InteractionActionSystem.start(offer, initiatedBy: .playerCommand)

        #expect(started.status == .running)
        #expect(started.elapsedSeconds == 0)
        #expect(started.initiator == .playerCommand)

        let partialProgress = try InteractionActionSystem.advance(
            started,
            motives: initialMotives,
            bySeconds: 3
        )
        #expect(partialProgress.action.elapsedSeconds == 3)
        #expect(partialProgress.action.status == .running)
        #expect(partialProgress.motives.level(for: .hunger) == 56)
        #expect(partialProgress.motives.level(for: .energy) == 47)

        let completion = try InteractionActionSystem.advance(
            partialProgress.action,
            motives: partialProgress.motives,
            bySeconds: 20
        )
        #expect(completion.action.elapsedSeconds == 10)
        #expect(completion.action.status == .completed)
        #expect(completion.motives.level(for: .hunger) == 70)
        #expect(completion.motives.level(for: .energy) == 40)
        #expect(throws: InteractionActionError.actionIsNotRunning) {
            try InteractionActionSystem.advance(
                completion.action,
                motives: completion.motives,
                bySeconds: 1
            )
        }
    }

    @Test func actionInterruptionAndFailurePreservePriorProgressAndEffects() throws {
        let offer = try makeOffer(
            motiveEffects: [MotiveSignal(motiveType: .hunger, strengthPerSecond: 2)],
            durationSeconds: 10
        )
        let initialMotives = try makeMotiveLevels([.hunger: 50])
        let started = InteractionActionSystem.start(offer, initiatedBy: .autonomy)
        let progress = try InteractionActionSystem.advance(
            started,
            motives: initialMotives,
            bySeconds: 2
        )
        let interrupted = try InteractionActionSystem.interrupt(
            progress.action,
            because: .cancelled
        )

        #expect(progress.motives.level(for: .hunger) == 54)
        #expect(interrupted.elapsedSeconds == 2)
        #expect(interrupted.status == .interrupted(.cancelled))
        #expect(interrupted.initiator == .autonomy)
        #expect(throws: InteractionActionError.actionIsNotRunning) {
            try InteractionActionSystem.fail(interrupted, because: .executionFailed)
        }

        let failed = try InteractionActionSystem.fail(started, because: .itemUnavailable)
        #expect(failed.elapsedSeconds == 0)
        #expect(failed.status == .failed(.itemUnavailable))
    }

    @Test func actionProgressRejectsInvalidElapsedTime() throws {
        let offer = try makeOffer()
        let action = InteractionActionSystem.start(offer, initiatedBy: .playerCommand)
        let motives = try makeMotiveLevels()

        for invalidElapsedSeconds in [-1, .infinity, .nan] {
            #expect(throws: MotiveLevelsError.invalidElapsedSeconds) {
                try InteractionActionSystem.advance(
                    action,
                    motives: motives,
                    bySeconds: invalidElapsedSeconds
                )
            }
        }
    }

    private func makeOffer(
        interactionID: String = "eligibility-test",
        itemInstanceID: String = "eligibility-instance",
        advertisedBenefits: [MotiveBenefit] = [],
        motiveEffects: [MotiveSignal] = [],
        durationSeconds: Double = 10,
        requiredPosture: SimPosture? = nil
    ) throws -> InteractionOffer {
        let itemDefinitionID = try #require(ItemDefinitionID("eligibility-item"))
        let itemInstanceID = try #require(ItemInstanceID(itemInstanceID))
        let interactionID = try #require(InteractionDefinitionID(interactionID))
        let interaction = try InteractionDefinition(
            id: interactionID,
            name: "Use item",
            advertisedBenefits: advertisedBenefits,
            motiveEffects: motiveEffects,
            durationSeconds: durationSeconds,
            requirements: InteractionRequirements(requiredPosture: requiredPosture)
        )
        let definition = try ItemDefinition(
            id: itemDefinitionID,
            identity: ItemIdentity(name: "Test item", itemTypes: .chair),
            signals: [],
            interactions: [interaction]
        )
        let catalog = try ItemDefinitionCatalog(definitions: [definition])
        let placedItem = PlacedItem(
            id: itemInstanceID,
            definitionID: itemDefinitionID,
            position: GridPosition(x: 0, y: 0)
        )

        return try #require(catalog.interactionOffers(for: placedItem).first)
    }

    private func makeMotiveLevels(
        _ overrides: [MotiveType: Double] = [:]
    ) throws -> MotiveLevels {
        var levels = Dictionary(
            uniqueKeysWithValues: MotiveType.allCases.map { ($0, 50.0) }
        )
        levels.merge(overrides) { _, override in override }
        return try MotiveLevels(levels: levels)
    }

    private func makeItemSnapshot(
        isAvailable: Bool,
        capacity: Int,
        occupancy: Int
    ) throws -> InteractionItemSnapshot {
        try InteractionItemSnapshot(
            itemInstanceID: #require(ItemInstanceID("eligibility-instance")),
            isAvailable: isAvailable,
            capacity: capacity,
            occupancy: occupancy
        )
    }
}
