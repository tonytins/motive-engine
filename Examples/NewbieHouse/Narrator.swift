import Foundation
import MotiveEngine

/// Turns simulation events and snapshots into readable text.
struct Narrator {
    let labels: Labels

    /// A line describing an event, or `nil` for events too frequent to print.
    func describe(_ event: SimulationEvent) -> String? {
        switch event {
        case .motivesChanged:
            // Motives change every step; they are summarized periodically instead.
            return nil
        case .buffsApplied(let simID, let effects):
            let motives = Set(effects.flatMap(\.signals).map(\.motiveType.rawValue)).sorted()
            return
                "\(labels.name(of: simID)) feels nearby ambience (\(motives.joined(separator: ", ")))"
        case .timedBuffApplied(let simID, let buff):
            return "\(labels.name(of: simID)) gains \(buff.id.rawValue)"
        case .timedBuffExpired(let simID, let buffID):
            return "\(labels.name(of: simID)) loses \(buffID.rawValue)"
        case .actionChanged(let simID, let action):
            return describe(action, by: simID)
        case .positionChanged(let simID, let from, let to):
            return "\(labels.name(of: simID)) walks (\(from.x),\(from.y)) -> (\(to.x),\(to.y))"
        case .currentLotChanged(let simID, _, let to):
            return "\(labels.name(of: simID)) moved to lot \(to?.rawValue ?? "none")"
        case .relationshipChanged(let from, let to, _, let current):
            return
                "\(labels.name(of: from))'s relationship with \(labels.name(of: to)) is now \(Self.format(current))"
        case .interactionCoolingDown(let interaction, let failures, let seconds):
            return
                "\(labels.name(of: interaction)) failed \(failures) time(s); free will waits \(Self.format(seconds))s"
        case .scriptDisabled(let interaction):
            return "\(labels.name(of: interaction)) script disabled; using its written effects"
        case .interactionDisabled(let interaction):
            return
                "\(labels.name(of: interaction)) disabled; it has no written effects to fall back on"
        case .packDisabled(let packID, .failingInteractions):
            return "content pack \(packID.rawValue) disabled: too many broken interactions"
        case .packDisabled(let packID, .dependencyDisabled(let dependency)):
            return "content pack \(packID.rawValue) disabled: it needs \(dependency.rawValue)"
        case .interactionEnabled(let interaction):
            return "\(labels.name(of: interaction)) re-enabled"
        case .packEnabled(let packID):
            return "content pack \(packID.rawValue) re-enabled"
        }
    }

    /// Prints the lot as a grid: items by letter, Sims by number.
    func printMap(_ snapshot: SimulationSnapshot) {
        guard let lot = snapshot.lots.first else { return }
        var rows = Array(
            repeating: Array(repeating: Character("."), count: lot.bounds.width),
            count: lot.bounds.height
        )
        for item in lot.placedItems {
            rows[item.position.y][item.position.x] = labels.symbol(of: item.id)
        }
        for (index, sim) in snapshot.sims.enumerated() {
            guard let position = sim.position else { continue }
            rows[position.y][position.x] = Character(String(index + 1))
        }
        print("")
        for row in rows {
            print("  " + String(row))
        }
        print("  " + labels.legend(for: snapshot))
    }

    /// Prints every Sim's motive levels and current activity.
    func printMotives(_ snapshot: SimulationSnapshot, at time: Double) {
        print("")
        print(
            "t=\(Self.format(time))s "
                + MotiveType.allCases.map { Self.pad($0.rawValue, 8) }.joined())
        for sim in snapshot.sims {
            let levels = MotiveType.allCases.map {
                Self.pad(Self.format(sim.motives.level(for: $0)), 8)
            }
            let activity = sim.activeAction.map { " -> \($0.offer.name)" } ?? " (idle)"
            print(Self.pad(labels.name(of: sim.id), 13) + levels.joined() + activity)
        }
        print("")
    }

    /// A whole number, for times and motive levels.
    static func format(_ value: Double) -> String {
        String(format: "%.0f", value)
    }

    private func describe(_ action: InteractionActionState, by simID: SimID) -> String? {
        let who = labels.name(of: simID)
        if let targetSimID = action.offer.targetSimID {
            let target = labels.name(of: targetSimID)
            switch action.status {
            case .running where action.elapsedSeconds == 0:
                let why = action.initiator == .playerCommand ? "player command" : "free will"
                return "\(who) approaches \(target) to \(action.offer.name.lowercased()) (\(why))"
            case .running:
                return nil
            case .completed:
                return "\(who) is done \(action.offer.name.lowercased()) with \(target)"
            case .interrupted(let reason):
                return "\(who) stopped \(action.offer.name.lowercased()) with \(target): \(reason)"
            case .failed(.scriptFailed(.runtime(let error))):
                return
                    "\(who) could not \(action.offer.name.lowercased()) with \(target): its script failed (\(error.message))"
            case .failed(.scriptFailed(.invalidEffect(let error))):
                return
                    "\(who) could not \(action.offer.name.lowercased()) with \(target): its script reported an invalid effect (\(error))"
            case .failed(let reason):
                return
                    "\(who) could not \(action.offer.name.lowercased()) with \(target): \(reason)"
            }
        }
        let item = labels.name(of: action.offer.itemInstanceID)
        switch action.status {
        case .running where action.elapsedSeconds == 0:
            let why = action.initiator == .playerCommand ? "player command" : "free will"
            return "\(who) heads for the \(item) to \(action.offer.name.lowercased()) (\(why))"
        case .running:
            return nil
        case .completed:
            return "\(who) is done with the \(item)"
        case .interrupted(let reason):
            return "\(who) stopped using the \(item): \(reason)"
        case .failed(.scriptFailed(.runtime(let error))):
            return "\(who) could not use the \(item): its script failed (\(error.message))"
        case .failed(.scriptFailed(.invalidEffect(let error))):
            return
                "\(who) could not use the \(item): its script reported an invalid effect (\(error))"
        case .failed(let reason):
            return "\(who) could not use the \(item): \(reason)"
        }
    }

    private static func pad(_ text: String, _ width: Int) -> String {
        text.count >= width ? text + " " : text + String(repeating: " ", count: width - text.count)
    }
}
