import Foundation
import MotiveEngine
import Testing

private func manifest(
    _ id: String,
    dependencies: [String] = [],
    overrides: [String] = []
) -> String {
    let dependencyElements = dependencies.map { #"<pack id="\#($0)"/>"# }.joined()
    let overrideElements = overrides.map { #"<item id="\#($0)"/>"# }.joined()
    return """
    <pack id="\(id)" name="\(id) pack" version="1">
      <dependencies>\(dependencyElements)</dependencies>
      <overrides>\(overrideElements)</overrides>
    </pack>
    """
}

/// One item with a single interaction restoring `motive`.
private func items(_ entries: [(id: String, motive: String)]) -> String {
    let items = entries.map { entry in
        """
        <item id="\(entry.id)" name="\(entry.id)">
          <modifiers><modifier>appliance</modifier></modifiers>
          <interactions>
            <interaction id="use" name="Use" duration="10">
              <advertises><motive name="\(entry.motive)" rate="2"/></advertises>
              <effects><motive name="\(entry.motive)" rate="2"/></effects>
            </interaction>
          </interactions>
        </item>
        """
    }
    return "<items>\(items.joined())</items>"
}

private func pack(_ files: [String: String]) throws -> ContentPack {
    try ContentPack(loadingFrom: MemorySource(files: files))
}

private func id(_ rawValue: String) throws -> ItemDefinitionID {
    try #require(ItemDefinitionID(rawValue))
}

private func packID(_ rawValue: String) throws -> ContentPackID {
    try #require(ContentPackID(rawValue))
}

@Suite("Content packs")
struct ContentPackTests {
    // MARK: Manifests

    @Test(arguments: ["", "base:core", "my mod", "tab\tid"])
    func packIDsRejectSeparatorsAndWhitespace(rawValue: String) {
        #expect(ContentPackID(rawValue) == nil)
    }

    @Test func manifestsDecodeWithDefaults() throws {
        let decoded = try ContentPackManifest(xmlData: Data(
            #"<pack id="base" name="Base Game" version="1"/>"#.utf8
        ))

        #expect(decoded.id == (try packID("base")))
        #expect(decoded.dependencies.isEmpty)
        #expect(decoded.overrides.isEmpty)
    }

    @Test func manifestsRejectInvalidValues() throws {
        let base = try packID("base")
        #expect(throws: ContentPackError.unsupportedVersion(base, version: 2)) {
            try ContentPackManifest(id: base, name: "Base", version: 2)
        }
        #expect(throws: Error.self) {
            try ContentPackManifest(xmlData: Data(#"<pack id="base" name="Base" version="one"/>"#.utf8))
        }
        #expect(throws: ContentPackError.self) {
            try ContentPackManifest(id: base, name: "", version: 1)
        }
        #expect(throws: ContentPackError.self) {
            try ContentPackManifest(id: base, name: "Base", version: 1, dependencies: [base])
        }
        #expect(throws: ContentPackError.self) {
            try ContentPackManifest(id: base, name: "Base", version: 1, dependencies: [packID("a"), packID("a")])
        }
        #expect(throws: ContentPackError.invalidOverride(base, definitionID: try id("fridge"))) {
            try ContentPackManifest(id: base, name: "Base", version: 1, overrides: [id("fridge")])
        }
        #expect(throws: ContentPackError.invalidOverride(base, definitionID: try id("base:fridge"))) {
            try ContentPackManifest(id: base, name: "Base", version: 1, overrides: [id("base:fridge")])
        }
    }

    @Test func manifestsIgnoreUnknownXMLFieldsAndRejectExternalEntities() throws {
        let manifest = try ContentPackManifest(xmlData: Data(
            #"""
            <pack id="base" name="Base" version="1" surprise="true">
              <future><dependencies><pack id="ignored"/></dependencies></future>
              <dependencies><pack id="mod" extra="true"/></dependencies>
            </pack>
            """#.utf8
        ))
        #expect(manifest.dependencies == [try packID("mod")])

        #expect(throws: Error.self) {
            try ContentPackManifest(xmlData: Data(
                #"""
                <!DOCTYPE pack [<!ENTITY outside SYSTEM "file:///etc/passwd">]>
                <pack id="base" name="&outside;" version="1"/>
                """#.utf8
            ))
        }
        #expect(throws: Error.self) {
            try ContentPackManifest(xmlData: Data(
                #"""
                <!DOCTYPE pack [<!ENTITY label "Base">]>
                <pack id="base" name="&label;" version="1"/>
                """#.utf8
            ))
        }
    }

    // MARK: Loading

    @Test func packsLoadManifestItemsAndScripts() throws {
        let loaded = try pack([
            "pack.xml": manifest("base"),
            "items.xml": """
            <items>
              <item id="fridge" name="Fridge" capacity="2">
                <modifiers><modifier>appliance</modifier></modifiers>
                <signals><motive name="fun" rate="0.5"/></signals>
                <interactions>
                  <interaction id="eat" name="Eat" duration="20" posture="standing" script="eat">
                    <advertises><motive name="hunger" rate="2"/></advertises>
                  </interaction>
                </interactions>
              </item>
            </items>
            """,
            "scripts/eat.rob": """
            state default
                func stateEntry()
                    effect.fulfill("hunger", 3)
                end
            end
            """,
        ])

        let fridge = try #require(loaded.definitions.first)
        let eat = try #require(fridge.interactions.first)
        #expect(loaded.manifest.id == (try packID("base")))
        #expect(fridge.id == (try id("fridge")))
        #expect(fridge.interactionCapacity == 2)
        #expect(fridge.signals == [MotiveSignal(motiveType: .fun, strengthPerSecond: 0.5)])
        #expect(eat.advertisedBenefits == [MotiveBenefit(motiveType: .hunger, expectedStrengthPerSecond: 2)])
        #expect(eat.motiveEffects.isEmpty)
        #expect(eat.requirements.requiredPosture == .standing)
        #expect(eat.script != nil)
    }

    @Test func packsWithoutItemsLoadEmpty() throws {
        #expect(try pack(["pack.xml": manifest("empty")]).definitions.isEmpty)
    }

    @Test func itemFilesRejectDuplicateMotiveRates() throws {
        let files = [
            "pack.xml": manifest("base"),
            "items.xml": """
            <items>
              <item id="lamp" name="Lamp">
                <modifiers/>
                <signals>
                  <motive name="fun" rate="1"/>
                  <motive name="fun" rate="2"/>
                </signals>
              </item>
            </items>
            """,
        ]

        do {
            _ = try pack(files)
            Issue.record("Expected duplicate motive rates to fail")
        } catch let ContentPackError.invalidFile(_, path, reason) {
            #expect(path == "items.xml")
            #expect(reason.contains("more than one"))
        }
    }

    @Test(arguments: [
        ([:], "pack.xml"),
        (["pack.xml": "<pack"], "pack.xml"),
        (["items.xml": "<items"], "items.xml"),
        (["items.xml": items([("fridge", "thirst")])], "items.xml"),
        (["items.xml": #"<items><item id="x" name="X"><modifiers/><interactions><interaction id="a" name="A" duration="1" script="missing"/></interactions></item></items>"#], "scripts/missing.rob"),
        (["items.xml": #"<items><item id="x" name="X"><modifiers/><interactions><interaction id="a" name="A" duration="1" script="bad"/></interactions></item></items>"#, "scripts/bad.rob": "state default"], "scripts/bad.rob"),
    ])
    func invalidFilesAreReportedWithTheirPath(files: [String: String], expectedPath: String) throws {
        var allFiles = files
        if allFiles["pack.xml"] == nil, expectedPath != "pack.xml" {
            allFiles["pack.xml"] = manifest("base")
        }

        do {
            _ = try pack(allFiles)
            Issue.record("Expected the pack to fail to load")
        } catch let ContentPackError.invalidFile(_, path, _) {
            #expect(path == expectedPath)
        }
    }

    @Test(arguments: ["/etc/passwd", "../outside.xml", "scripts/../../x", "a//b", "./pack.xml", #"scripts\eat.rob"#, ""])
    func directorySourcesRejectPathsOutsideThePack(path: String) {
        let source = DirectoryContentSource(directory: FileManager.default.temporaryDirectory)

        #expect(throws: ContentPackError.invalidPath(path)) {
            try source.data(atPath: path)
        }
    }

    @Test func unpackedFoldersLoadThroughTheDirectorySource() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("motive-engine-pack-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: folder.appendingPathComponent("scripts"),
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data(manifest("base").utf8).write(to: folder.appendingPathComponent("pack.xml"))
        try Data(items([("fridge", "hunger")]).utf8).write(to: folder.appendingPathComponent("items.xml"))

        let source = DirectoryContentSource(directory: folder)
        let loaded = try ContentPack(loadingFrom: source)

        #expect(loaded.definitions.map(\.id) == [try id("fridge")])
        #expect(try source.data(atPath: "swaf.xml") == nil)
    }

    @Test func schemaExamplesLoadAndCompose() throws {
        let examplesFolder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../schema/examples")
        let base = try pack(["pack.xml": manifest("base"), "items.xml": items([("fridge", "hunger")])])
        let mod = try pack([
            "pack.xml": try String(contentsOf: examplesFolder.appendingPathComponent("pack.xml"), encoding: .utf8),
            "items.xml": try String(contentsOf: examplesFolder.appendingPathComponent("items.xml"), encoding: .utf8),
            "scripts/feast.rob": """
            state default
                func stateEntry()
                    effect.fulfill("hunger", 3)
                end
            end
            """,
        ])

        let composition = try ContentComposer.compose([base, mod])

        #expect(composition.catalog.definitions.map(\.id.rawValue) == ["base:fridge", "kitchen-plus:radio"])
        #expect(composition.owner(of: try id("base:fridge")) == (try packID("kitchen-plus")))
    }

    @Test func directorySourcesRejectLinksThatLeaveThePack() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("motive-engine-link-\(UUID().uuidString)")
        let folder = root.appendingPathComponent("pack")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("secret".utf8).write(to: root.appendingPathComponent("secret.txt"))
        try Data("inside".utf8).write(to: folder.appendingPathComponent("real.txt"))
        try FileManager.default.createSymbolicLink(
            at: folder.appendingPathComponent("escape.txt"),
            withDestinationURL: root.appendingPathComponent("secret.txt")
        )
        try FileManager.default.createSymbolicLink(
            at: folder.appendingPathComponent("alias.txt"),
            withDestinationURL: folder.appendingPathComponent("real.txt")
        )
        let source = DirectoryContentSource(directory: folder)

        #expect(throws: ContentPackError.invalidPath("escape.txt")) {
            try source.data(atPath: "escape.txt")
        }
        #expect(try source.data(atPath: "alias.txt") == Data("inside".utf8))
    }

    @Test func newbieHouseExampleContentLoadsAndCoversItsLayout() throws {
        let example = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Examples/NewbieHouse")
        let packs = try ["base", "newbie-extras", "broken-gadgets"].map { name in
            try ContentPack(loadingFrom: DirectoryContentSource(
                directory: example.appendingPathComponent("Content/\(name)")
            ))
        }

        let composition = try ContentComposer.compose(packs)
        let layout = try LotLayout(xmlData: Data(contentsOf: example.appendingPathComponent("lot.xml")))

        // The default policy rejects any placement whose content is missing.
        let lotID = try #require(LotID("newbie-lot"))
        let world = try layout.makeState(lotID: lotID, catalog: composition.catalog)

        #expect(composition.owner(of: try id("base:television")) == (try packID("newbie-extras")))
        #expect(world.skippedItems.isEmpty)
        #expect(world.state.lots.values.first?.placedItems.count == layout.items.count)
        let bob = try #require(SimID("bob"))
        let betty = try #require(SimID("betty"))
        #expect(layout.relationships.count == 2)
        #expect(layout.relationships.contains {
            $0.fromSimID == bob && $0.toSimID == betty && $0.value == 35
        })
        #expect(layout.relationships.contains {
            $0.fromSimID == betty && $0.toSimID == bob && $0.value == 45
        })
    }

    @Test func newbieHouseFilesReferenceTheirSchemas() throws {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../..")
            .standardizedFileURL
        let schemaBase = "https://raw.githubusercontent.com/tonytins/motive-engine/main/schema/"
        let schemaNames = [
            "pack.xml": "pack.xsd", "items.xml": "pack-items.xsd", "lot.xml": "lot.xsd",
            "swaf.xml": "swaf.xsd",
        ]
        let files = try #require(FileManager.default.enumerator(
            at: repository.appendingPathComponent("Examples/NewbieHouse"),
            includingPropertiesForKeys: nil
        )).compactMap { $0 as? URL }.filter { $0.pathExtension == "xml" }

        #expect(files.count == 8)
        for file in files {
            let schemaName = try #require(schemaNames[file.lastPathComponent], "\(file.path)")
            let document = try String(contentsOf: file, encoding: .utf8)
            let schema = try String(
                contentsOf: repository.appendingPathComponent("schema/\(schemaName)"),
                encoding: .utf8
            )

            #expect(document.contains("xsi:noNamespaceSchemaLocation=\"\(schemaBase + schemaName)\""), "\(file.path)")
            #expect(schema.contains("<xs:schema"), "\(schemaName)")
        }
    }

    // MARK: Composition

    @Test func compositionQualifiesIDsAndOrdersDependenciesFirst() throws {
        let mod = try pack(["pack.xml": manifest("mod", dependencies: ["base"]), "items.xml": items([("lamp", "fun")])])
        let base = try pack(["pack.xml": manifest("base"), "items.xml": items([("fridge", "hunger")])])
        let extra = try pack(["pack.xml": manifest("extra")])

        let composition = try ContentComposer.compose([mod, extra, base])

        #expect(composition.loadOrder == [try packID("extra"), try packID("base"), try packID("mod")])
        #expect(composition.catalog.definitions.map(\.id.rawValue) == ["base:fridge", "mod:lamp"])
        #expect(composition.owner(of: try id("base:fridge")) == (try packID("base")))
        #expect(composition.conflicts.isEmpty)
    }

    @Test func compositionRejectsBrokenPackSets() throws {
        let base = try pack(["pack.xml": manifest("base")])
        let mod = try pack(["pack.xml": manifest("mod", dependencies: ["base"])])
        let loopA = try pack(["pack.xml": manifest("a", dependencies: ["b"])])
        let loopB = try pack(["pack.xml": manifest("b", dependencies: ["a"])])

        #expect(throws: ContentPackError.duplicatePack(try packID("base"))) {
            try ContentComposer.compose([base, base])
        }
        #expect(throws: ContentPackError.missingDependency(try packID("mod"), dependency: try packID("base"))) {
            try ContentComposer.compose([mod])
        }
        #expect(throws: ContentPackError.dependencyCycle([try packID("a"), try packID("b")])) {
            try ContentComposer.compose([loopA, loopB])
        }
    }

    @Test func declaredOverridesReplaceDependencyContent() throws {
        let base = try pack(["pack.xml": manifest("base"), "items.xml": items([("fridge", "hunger")])])
        let mod = try pack([
            "pack.xml": manifest("mod", dependencies: ["base"], overrides: ["base:fridge"]),
            "items.xml": items([("base:fridge", "fun")]),
        ])

        let composition = try ContentComposer.compose([base, mod])

        let fridge = try #require(composition.catalog.definition(for: id("base:fridge")))
        #expect(fridge.interactions.first?.motiveEffects == [MotiveSignal(motiveType: .fun, strengthPerSecond: 2)])
        #expect(composition.owner(of: try id("base:fridge")) == (try packID("mod")))
    }

    @Test func invalidOverridesAreRejected() throws {
        let base = try pack(["pack.xml": manifest("base"), "items.xml": items([("fridge", "hunger")])])
        let other = try pack(["pack.xml": manifest("other"), "items.xml": items([("sofa", "energy")])])
        let undeclared = try pack([
            "pack.xml": manifest("mod", dependencies: ["base"]),
            "items.xml": items([("base:fridge", "fun")]),
        ])
        let notDependency = try pack([
            "pack.xml": manifest("mod", dependencies: ["base"], overrides: ["other:sofa"]),
            "items.xml": items([("other:sofa", "fun")]),
        ])
        let missingTarget = try pack([
            "pack.xml": manifest("mod", dependencies: ["base"], overrides: ["base:oven"]),
            "items.xml": items([("base:oven", "fun")]),
        ])
        let neverDefined = try pack(["pack.xml": manifest("mod", dependencies: ["base"], overrides: ["base:fridge"])])
        let malformed = try pack(["pack.xml": manifest("mod"), "items.xml": items([(":lamp", "fun")])])
        let mod = try packID("mod")

        #expect(throws: ContentPackError.invalidOverride(mod, definitionID: try id("base:fridge"))) {
            try ContentComposer.compose([base, undeclared])
        }
        #expect(throws: ContentPackError.overrideTargetMissing(mod, definitionID: try id("other:sofa"))) {
            try ContentComposer.compose([other, base, notDependency])
        }
        #expect(throws: ContentPackError.overrideTargetMissing(mod, definitionID: try id("base:oven"))) {
            try ContentComposer.compose([base, missingTarget])
        }
        #expect(throws: ContentPackError.overrideNotDefined(mod, definitionID: try id("base:fridge"))) {
            try ContentComposer.compose([base, neverDefined])
        }
        #expect(throws: ContentPackError.invalidOverride(mod, definitionID: try id(":lamp"))) {
            try ContentComposer.compose([malformed])
        }
    }

    @Test func competingOverridesUseTheLatestPackAndReportTheConflict() throws {
        let base = try pack(["pack.xml": manifest("base"), "items.xml": items([("fridge", "hunger")])])
        let first = try pack([
            "pack.xml": manifest("first", dependencies: ["base"], overrides: ["base:fridge"]),
            "items.xml": items([("base:fridge", "fun")]),
        ])
        let second = try pack([
            "pack.xml": manifest("second", dependencies: ["base"], overrides: ["base:fridge"]),
            "items.xml": items([("base:fridge", "social")]),
        ])

        let composition = try ContentComposer.compose([base, first, second])

        #expect(composition.owner(of: try id("base:fridge")) == (try packID("second")))
        let conflict = try #require(composition.conflicts.first)
        #expect(composition.conflicts.count == 1)
        #expect(conflict.definitionID == (try id("base:fridge")))
        #expect(conflict.packIDs == [try packID("first"), try packID("second")])
    }

    @Test func composedContentRunsInASession() throws {
        let base = try pack([
            "pack.xml": manifest("base"),
            "items.xml": """
            <items>
              <item id="fridge" name="Fridge">
                <modifiers><modifier>appliance</modifier></modifiers>
                <interactions>
                  <interaction id="eat" name="Eat" duration="10" script="eat">
                    <advertises><motive name="hunger" rate="2"/></advertises>
                  </interaction>
                </interactions>
              </item>
            </items>
            """,
            "scripts/eat.rob": """
            state default
                func stateEntry()
                    effect.fulfill("hunger", 3)
                end
            end
            """,
        ])
        let composition = try ContentComposer.compose([base])
        let simID = try #require(SimID("bob"))
        let lot = try LotState(
            id: #require(LotID("home")),
            bounds: GridSize(width: 3, height: 1),
            placedItems: [PlacedItem(id: #require(ItemInstanceID("fridge-1")), definitionID: id("base:fridge"), position: GridPosition(x: 2, y: 0))]
        )
        var levels = Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 80.0) })
        levels[.hunger] = 20
        var session = try SimulationSession(
            state: SimulationState(
                sims: [SimStateData(id: simID, motives: MotiveLevels(levels: levels), posture: .standing, currentLotID: lot.id, position: GridPosition(x: 0, y: 0))],
                households: [],
                lots: [lot]
            ),
            itemCatalog: composition.catalog,
            motiveDecayRates: MotiveDecayRates(ratesPerSecond: Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 0.0) }))
        )

        try session.step(bySeconds: 0)

        #expect(session.state.sim(for: simID)?.activeAction?.motiveEffects == [
            MotiveSignal(motiveType: .hunger, strengthPerSecond: 3),
        ])
    }
}
