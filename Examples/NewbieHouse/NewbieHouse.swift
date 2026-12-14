import ArgumentParser
import Foundation
import MotiveEngine
import MotiveEngineSWAF

/// Runs Bob and Betty Newbie through a short simulation, printing events and
/// motive levels as time advances.
///
/// Items come from content packs in the bundled `Content` folder: the `base`
/// pack and the `newbie-extras` mod, which overrides the base television and
/// adds an aquarium. `lot.xml` is a `LotLayout`: it places items and Sims and
/// gives each Sim a directed friendship value. The standalone `swaf.xml`
/// catalog supplies friendship wants, a boredom fear, and a lifetime goal.
///
/// The example runs its own friendship policy: a completed conversation raises
/// both Sims' directed values, and crossing the friend or best-friend threshold
/// reports an event and records a targeted SWAF memory. Pass `--help` to list
/// the options.
@main
struct NewbieHouse: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "NewbieHouse",
        abstract: "Simulates two Sims in a small house and prints what happens.",
        discussion: """
        Items come from the bundled base and newbie-extras packs. The bundled
        lot.xml places the Sims and items, and swaf.xml supplies wants, fears,
        and a lifetime goal. Any pack folders given as arguments load after the
        bundled packs.
        """,
    )

    /// Also loads the `broken-gadgets` mod, whose scripts always fail, to show
    /// cooldowns, fallbacks, and disabled content.
    @Flag(
        name: .customLong("broken-mod"),
        help: "Also load the broken-gadgets mod, whose scripts always fail.",
    )
    var loadsBrokenMod = false

    /// A layout to use instead of the bundled `lot.xml`.
    @Option(help: "A layout to use instead of the bundled lot.xml.")
    var lot: String?

    /// The URL of `lot`, or `nil` to use the bundled layout.
    private var lotURL: URL? {
        lot.map { URL(fileURLWithPath: $0) }
    }

    /// Pack folders to load after the bundled packs.
    @Argument(help: "Pack folders to load after the bundled packs.")
    var extraPackFolders: [String] = []

    private static let stepSeconds = 5.0
    private static let stepCount = 36
    private static let summaryInterval = 6
    private static let chatsToDemonstrate = 3

    private enum Content {
        static let chatDefinitionID = "social:chat"
        static let chatInteractionID = "chat"
    }

    mutating func run() throws {
        let content = try ContentLoading.load(
            includingBrokenMod: loadsBrokenMod,
            extraPacks: extraPackFolders.map { URL(fileURLWithPath: $0) },
        )
        let layoutURL = try lotURL ?? ContentLoading.bundledURL("lot", extension: "xml")
        let layout = try LotLayout(xmlData: Data(contentsOf: layoutURL))
        guard let lotID = LotID("newbie-lot") else {
            throw NewbieHouseError.invalidIdentifier("newbie-lot")
        }

        // A game would warn about items from packs that aren't installed; this
        // example lists them and leaves them off the lot.
        let world = try layout.makeState(lotID: lotID, catalog: content.catalog, missingContent: .skip)
        let missingPacks = Set(world.skippedItems.compactMap {
            $0.definitionID.rawValue.split(separator: ":").first.map(String.init)
        })
        if !missingPacks.isEmpty {
            print("Skipped items from packs that aren't loaded: \(missingPacks.sorted().joined(separator: ", "))\n")
        }

        let labels = Labels(layout: layout, skippedItems: world.skippedItems, catalog: content.catalog)
        let narrator = Narrator(labels: labels)
        let swafURL = try ContentLoading.bundledURL("swaf", extension: "xml")
        let swafCatalog = try WantFearCatalog(xmlData: Data(contentsOf: swafURL))
        let simIDs = layout.sims.map(\.id).sorted { $0.rawValue < $1.rawValue }
        var goals = try Goals(catalog: swafCatalog, labels: labels, simIDs: simIDs)

        guard let bob = SimID("bob"),
              let betty = SimID("betty"),
              let chatInteractionID = InteractionDefinitionID(Content.chatInteractionID)
        else {
            throw NewbieHouseError.invalidIdentifier("bob, betty, or chat")
        }

        var session = try SimulationSession(
            state: world.state,
            content: content,
            motiveDecayRates: Self.decayRates(),
            buffRules: Self.buffRules(),
            scriptFailurePolicy: ScriptFailurePolicy(
                cooldownSeconds: 20,
                failuresBeforeDisabling: 2,
                disabledInteractionsBeforeDisablingPack: 3
            ),
            simInteractionDefinitions: try Self.socialInteractions()
        )

        let start = SimulationSnapshot(state: session.state)
        let placedCount = layout.items.count - world.skippedItems.count
        print("Newbie house: \(layout.size.width)x\(layout.size.height) lot, \(placedCount) items placed")
        narrator.printMap(start)
        narrator.printMotives(start, at: 0)
        for line in try goals.boardLines(start) {
            print(line)
        }

        // Betty heads straight for the shower at the player's request.
        // Bob is left to his own free will.
        var pendingCommands: [SimulationCommand] = []
        if let shower = ItemInstanceID("shower"),
           let takeShower = InteractionDefinitionID("shower")
        {
            pendingCommands.append(.startInteraction(simID: betty, itemInstanceID: shower, interactionDefinitionID: takeShower))
        }

        var latest = start
        var nextChatStep = 8
        var scheduledChats = 0
        var completedChats = 0

        for stepIndex in 1 ... Self.stepCount {
            let time = Double(stepIndex) * Self.stepSeconds

            // The player asks the Sims to talk at intervals until the
            // friendship story is complete. A running conversation is left
            // alone; any other action is cancelled so the request happens now.
            let chatInProgress = latest.sims.contains { $0.activeAction?.offer.targetSimID != nil }
            if completedChats < Self.chatsToDemonstrate,
               !chatInProgress,
               stepIndex >= nextChatStep
            {
                for sim in latest.sims where sim.activeAction != nil {
                    pendingCommands.append(.cancelInteraction(simID: sim.id))
                }
                let actor = scheduledChats.isMultiple(of: 2) ? bob : betty
                let target = actor == bob ? betty : bob
                pendingCommands.append(
                    .startSimInteraction(
                        simID: actor,
                        targetSimID: target,
                        interactionDefinitionID: chatInteractionID
                    )
                )
                scheduledChats += 1
                nextChatStep = stepIndex + 9
            }

            let result = try session.step(bySeconds: Self.stepSeconds, commands: pendingCommands)
            pendingCommands = []
            latest = result.snapshot

            for line in result.events.compactMap(narrator.describe) {
                print("[t=\(Narrator.format(time))s] \(line)")
            }

            pendingCommands += try SocialMilestones.relationshipCommands(
                after: result.events,
                relationships: result.snapshot.relationships
            )
            completedChats += result.events.filter { event in
                guard case let .actionChanged(_, action) = event else {
                    return false
                }
                return action.status == .completed && action.offer.targetSimID != nil
            }.count

            var goalLines: [String] = []
            for case let .relationshipChanged(from, to, previous, current) in result.events {
                for milestone in SocialMilestones.milestones(
                    from: from,
                    to: to,
                    previous: previous,
                    current: current
                ) {
                    let update = try goals.report(milestone, sims: result.snapshot.sims)
                    goalLines += update.lines
                    pendingCommands += update.commands
                }
            }
            let goalUpdate = try goals.observe(
                events: result.events,
                sims: result.snapshot.sims,
                overSeconds: Self.stepSeconds
            )
            goalLines += goalUpdate.lines
            pendingCommands += goalUpdate.commands
            for line in goalLines {
                print("[t=\(Narrator.format(time))s] \(line)")
            }

            if stepIndex.isMultiple(of: Self.summaryInterval) || stepIndex == Self.stepCount {
                narrator.printMap(result.snapshot)
                narrator.printMotives(result.snapshot, at: time)
                for line in try goals.statusLines(result.snapshot) {
                    print(line)
                }
                print("")
            }
        }

        if !session.contentHealth.disabledPacks.isEmpty {
            let packs = session.contentHealth.disabledPacks.keys.map(\.rawValue).sorted()
            print("Disabled until re-enabled by the player: \(packs.joined(separator: ", "))")
        }
    }

    /// One code-supplied Sim interaction. The SWAF catalog's chat want uses the
    /// same interaction ID.
    private static func socialInteractions() throws -> [ItemDefinition] {
        guard let definitionID = ItemDefinitionID(Content.chatDefinitionID),
              let interactionID = InteractionDefinitionID(Content.chatInteractionID)
        else {
            throw NewbieHouseError.invalidIdentifier(Content.chatDefinitionID)
        }
        return [
            try ItemDefinition(
                id: definitionID,
                identity: ItemIdentity(name: "Chat", itemTypes: .sim),
                signals: [],
                interactions: [
                    try InteractionDefinition(
                        id: interactionID,
                        name: "Chat",
                        advertisedBenefits: [
                            MotiveBenefit(motiveType: .social, expectedStrengthPerSecond: 3)
                        ],
                        motiveEffects: [
                            MotiveSignal(motiveType: .social, strengthPerSecond: 3)
                        ],
                        durationSeconds: 10
                    )
                ]
            )
        ]
    }

    private static func buffRules() throws -> BuffRuleSet {
        guard let ambientID = BuffID("ambient") else {
            throw NewbieHouseError.invalidIdentifier("ambient")
        }
        return try BuffRuleSet(rules: [AmbientBuffRule(id: ambientID, radius: 2)])
    }

    private static func decayRates() throws -> MotiveDecayRates {
        try MotiveDecayRates(ratesPerSecond: [
            .hunger: 0.30,
            .energy: 0.15,
            .hygiene: 0.20,
            .bladder: 0.35,
            .social: 0.10,
            .fun: 0.25,
        ])
    }
}
