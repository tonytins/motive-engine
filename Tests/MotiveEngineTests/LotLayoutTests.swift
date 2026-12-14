import Foundation
import MotiveEngine
import Testing

private let allMotives = """
    <motives>
      <motive name="hunger" level="25"/>
      <motive name="energy" level="70"/>
      <motive name="hygiene" level="80"/>
      <motive name="bladder" level="60"/>
      <motive name="social" level="55"/>
      <motive name="fun" level="40"/>
    </motives>
    """

/// A layout with the given item and Sim XML entries.
private func layoutXML(
    width: Int = 4,
    height: Int = 3,
    version: Int? = nil,
    household: String? = "newbie",
    items: [String],
    sims: [String],
    relationships: [String] = []
) -> Data {
    let householdAttribute = household.map { #" household="\#($0)""# } ?? ""
    let versionAttribute =
        version.map { #" version="\#($0)""# }
        ?? (relationships.isEmpty ? "" : #" version="2""#)
    let relationshipsElement =
        relationships.isEmpty
        ? ""
        : "<relationships>\(relationships.joined())</relationships>"
    return Data(
        #"""
        <lot width="\#(width)" height="\#(height)"\#(householdAttribute)\#(versionAttribute)>
          <items>\#(items.joined())</items>
          <sims>\#(sims.joined())</sims>
          \#(relationshipsElement)
        </lot>
        """#.utf8)
}

private func item(_ id: String, _ definition: String, x: Int, y: Int = 0) -> String {
    #"<item id="\#(id)" definition="\#(definition)" x="\#(x)" y="\#(y)"/>"#
}

private func sim(
    _ id: String,
    name: String? = nil,
    x: Int,
    y: Int = 2,
    motives: String = allMotives
) -> String {
    #"<sim id="\#(id)" name="\#(name ?? id.capitalized)" x="\#(x)" y="\#(y)">\#(motives)</sim>"#
}

private func relationship(_ from: String, _ to: String, value: Double) -> String {
    #"<relationship from="\#(from)" to="\#(to)" value="\#(value)"/>"#
}

/// A catalog with `base:fridge` and `base:television`.
private func makeCatalog() throws -> ItemDefinitionCatalog {
    try ItemDefinitionCatalog(
        definitions: ["base:fridge", "base:television"].map {
            try ItemDefinition(
                id: #require(ItemDefinitionID($0)),
                identity: ItemIdentity(name: $0, itemTypes: .appliance),
                signals: []
            )
        })
}

private func lotID() throws -> LotID {
    try #require(LotID("home"))
}

@Suite("Lot layouts")
struct LotLayoutTests {
    @Test func layoutsParseAndBuildAValidatedWorld() throws {
        let layout = try LotLayout(
            xmlData: layoutXML(
                items: [item("fridge", "base:fridge", x: 0), item("tv", "base:television", x: 3)],
                sims: [sim("bob", x: 1), sim("betty", x: 2)]
            ))

        let world = try layout.makeState(lotID: lotID(), catalog: makeCatalog())

        let bobID = try #require(SimID("bob"))
        let householdID = try #require(HouseholdID("newbie"))
        let bob = try #require(world.state.sim(for: bobID))
        let household = try #require(world.state.household(for: householdID))
        #expect(layout.sims.map(\.name) == ["Bob", "Betty"])
        #expect(bob.position == GridPosition(x: 1, y: 2))
        #expect(bob.currentLotID == (try lotID()))
        #expect(bob.posture == .standing)
        #expect(bob.motives.level(for: .hunger) == 25)
        #expect(household.memberIDs.map(\.rawValue) == ["bob", "betty"])
        #expect(
            world.state.lot(for: try lotID())?.placedItems.map(\.id.rawValue) == ["fridge", "tv"])
        #expect(world.skippedItems.isEmpty)
    }

    @Test func layoutsWithoutAHouseholdBuildNone() throws {
        let layout = try LotLayout(
            xmlData: layoutXML(household: nil, items: [], sims: [sim("bob", x: 1)]))

        let world = try layout.makeState(lotID: lotID(), catalog: makeCatalog())

        #expect(world.state.households.isEmpty)
    }

    @Test func missingContentIsRejectedUnlessTheGameSkipsIt() throws {
        let layout = try LotLayout(
            xmlData: layoutXML(
                items: [item("fridge", "base:fridge", x: 0), item("radio", "mod:radio", x: 1)],
                sims: []
            ))

        let radio = try #require(ItemDefinitionID("mod:radio"))
        #expect(throws: LotLayoutError.missingDefinition(radio)) {
            try layout.makeState(lotID: lotID(), catalog: makeCatalog())
        }
        let world = try layout.makeState(
            lotID: lotID(), catalog: makeCatalog(), missingContent: .skip)
        #expect(world.skippedItems.map(\.id.rawValue) == ["radio"])
        #expect(world.state.lot(for: try lotID())?.placedItems.map(\.id.rawValue) == ["fridge"])
    }

    @Test(arguments: [
        (layoutXML(width: 0, items: [], sims: []), LotLayoutError.invalidSize),
        (
            layoutXML(
                items: [item("a", "base:fridge", x: 0), item("a", "base:fridge", x: 1)], sims: []),
            LotLayoutError.duplicateItem(ItemInstanceID("a")!)
        ),
        (
            layoutXML(items: [], sims: [sim("bob", x: 0), sim("bob", x: 1)]),
            LotLayoutError.duplicateSim(SimID("bob")!)
        ),
        (
            layoutXML(items: [], sims: [sim("bob", name: "", x: 0)]),
            LotLayoutError.emptyName(SimID("bob")!)
        ),
        (
            layoutXML(
                items: [],
                sims: [
                    sim(
                        "bob",
                        x: 0,
                        motives: #"<motives><motive name="thirst" level="2"/></motives>"#
                    )
                ]), LotLayoutError.unknownMotive(simID: SimID("bob")!, motive: "thirst")
        ),
    ])
    func invalidLayoutsAreRejected(xml: Data, expectedError: LotLayoutError) {
        #expect(throws: expectedError) {
            try LotLayout(xmlData: xml)
        }
    }

    @Test func incompleteMotivesAndOutOfBoundsPositionsAreRejected() throws {
        #expect(throws: MotiveLevelsError.self) {
            try LotLayout(
                xmlData: layoutXML(
                    items: [],
                    sims: [
                        sim(
                            "bob", x: 0,
                            motives: #"<motives><motive name="hunger" level="50"/></motives>"#)
                    ]
                ))
        }

        let outside = try LotLayout(
            xmlData: layoutXML(items: [item("fridge", "base:fridge", x: 9)], sims: []))
        #expect(throws: LotStateError.self) {
            try outside.makeState(lotID: lotID(), catalog: makeCatalog())
        }
        let overlapping = try LotLayout(
            xmlData: layoutXML(items: [], sims: [sim("bob", x: 1), sim("betty", x: 1)]))
        #expect(throws: SimulationStateError.self) {
            try overlapping.makeState(lotID: lotID(), catalog: makeCatalog())
        }
    }

    @Test func duplicateMotiveElementsAreRejected() throws {
        let duplicateMotives = #"""
            <motives>
              <motive name="hunger" level="25"/>
              <motive name="hunger" level="50"/>
              <motive name="energy" level="70"/>
              <motive name="hygiene" level="80"/>
              <motive name="bladder" level="60"/>
              <motive name="social" level="55"/>
              <motive name="fun" level="40"/>
            </motives>
            """#
        #expect(throws: Error.self) {
            try LotLayout(
                xmlData: layoutXML(items: [], sims: [sim("bob", x: 1, motives: duplicateMotives)]))
        }
    }

    @Test func legacyPerSimRelationshipAttributeIsAcceptedButIgnored() throws {
        let layout = try LotLayout(
            xmlData: layoutXML(
                items: [],
                sims: [
                    #"<sim id="bob" name="Bob" x="1" y="2" relationship="30">\#(allMotives)</sim>"#
                ]
            ))

        #expect(layout.sims.count == 1)
        #expect(layout.relationships.isEmpty)
    }

    @Test func relationshipSectionRequiresVersionTwo() {
        #expect(throws: LotLayoutError.relationshipsRequireVersion2) {
            try LotLayout(
                xmlData: layoutXML(
                    version: 1,
                    items: [],
                    sims: [sim("bob", x: 0), sim("betty", x: 1)],
                    relationships: [relationship("bob", "betty", value: 65)]
                ))
        }
    }

    @Test func unsupportedLotVersionIsRejected() {
        #expect(throws: LotLayoutError.unsupportedVersion(3)) {
            try LotLayout(xmlData: layoutXML(version: 3, items: [], sims: []))
        }
    }

    @Test func directedRelationshipsAreLoadedIntoTheWorld() throws {
        let layout = try LotLayout(
            xmlData: layoutXML(
                items: [],
                sims: [sim("bob", x: 0), sim("betty", x: 1)],
                relationships: [
                    relationship("bob", "betty", value: 72),
                    relationship("betty", "bob", value: 35),
                ]
            ))

        let world = try layout.makeState(lotID: lotID(), catalog: makeCatalog())
        let bob = try #require(SimID("bob"))
        let betty = try #require(SimID("betty"))

        #expect(world.state.relationship(from: bob, to: betty) == 72)
        #expect(world.state.relationship(from: betty, to: bob) == 35)
        #expect(world.state.relationships.map(\.fromSimID) == [betty, bob])
    }

    @Test func invalidRelationshipPairsAreRejected() throws {
        let bob = sim("bob", x: 0)
        let betty = sim("betty", x: 1)

        #expect(throws: LotLayoutError.missingRelationshipSim(try #require(SimID("unknown")))) {
            try LotLayout(
                xmlData: layoutXML(
                    items: [],
                    sims: [bob, betty],
                    relationships: [relationship("bob", "unknown", value: 50)]
                ))
        }
        #expect(throws: LotLayoutError.selfRelationship(try #require(SimID("bob")))) {
            try LotLayout(
                xmlData: layoutXML(
                    items: [],
                    sims: [bob, betty],
                    relationships: [relationship("bob", "bob", value: 50)]
                ))
        }
        #expect(
            throws: LotLayoutError.duplicateRelationshipPair(
                from: try #require(SimID("bob")),
                to: try #require(SimID("betty"))
            )
        ) {
            try LotLayout(
                xmlData: layoutXML(
                    items: [],
                    sims: [bob, betty],
                    relationships: [
                        relationship("bob", "betty", value: 50),
                        relationship("bob", "betty", value: 75),
                    ]
                ))
        }
        #expect(throws: Error.self) {
            try LotLayout(
                xmlData: layoutXML(
                    items: [],
                    sims: [bob, betty],
                    relationships: [relationship("bob", "betty", value: 101)]
                ))
        }
    }

    @Test func schemaExampleParsesAndBuilds() throws {
        let exampleURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../schema/examples/lot.xml")
        let layout = try LotLayout(xmlData: Data(contentsOf: exampleURL))
        let world = try layout.makeState(lotID: lotID(), catalog: makeCatalog())

        #expect(world.state.sims.count == 2)
        #expect(world.state.lot(for: try lotID())?.placedItems.count == 2)
        #expect(world.state.relationships.count == 2)
    }
}
