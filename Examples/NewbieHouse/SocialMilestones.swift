import MotiveEngine

/// NewbieHouse's friendship policy over the engine's directed relationship
/// values.
///
/// The engine stores and validates relationship values but never decides that
/// two Sims are friends. This example reports a milestone when a directed value
/// crosses one of its thresholds, and raises both directions after a completed
/// conversation.
enum SocialMilestones {
    /// The value at which one Sim considers another a friend.
    static let friendThreshold = 60.0

    /// The value at which one Sim considers another a best friend.
    static let bestFriendThreshold = 85.0

    /// How much a completed conversation raises each directed value.
    static let gainPerConversation = 20.0

    /// Milestones crossed by one directed relationship change.
    ///
    /// A missing previous value means the neutral 50 that social scoring also
    /// uses. Upward changes report the friend threshold before the best-friend
    /// threshold; downward changes report the reverse.
    static func milestones(
        from fromSimID: SimID,
        to toSimID: SimID,
        previous: Double?,
        current: Double
    ) -> [SocialMilestone] {
        let old = previous ?? 50
        var milestones: [SocialMilestone] = []
        if old < friendThreshold, current >= friendThreshold {
            milestones.append(
                SocialMilestone(kind: .madeFriend, fromSimID: fromSimID, toSimID: toSimID)
            )
        }
        if old < bestFriendThreshold, current >= bestFriendThreshold {
            milestones.append(
                SocialMilestone(kind: .madeBestFriend, fromSimID: fromSimID, toSimID: toSimID)
            )
        }
        if old >= bestFriendThreshold, current < bestFriendThreshold {
            milestones.append(
                SocialMilestone(kind: .lostBestFriend, fromSimID: fromSimID, toSimID: toSimID)
            )
        }
        if old >= friendThreshold, current < friendThreshold {
            milestones.append(
                SocialMilestone(kind: .lostFriend, fromSimID: fromSimID, toSimID: toSimID)
            )
        }
        return milestones
    }

    /// Relationship commands that raise both directions after each completed
    /// conversation in one step.
    static func relationshipCommands(
        after events: [SimulationEvent],
        relationships: [SimRelationship]
    ) throws -> [SimulationCommand] {
        var commands: [SimulationCommand] = []
        for case let .actionChanged(simID, action) in events {
            guard action.status == .completed, let targetSimID = action.offer.targetSimID else {
                continue
            }
            for (fromSimID, toSimID) in [(simID, targetSimID), (targetSimID, simID)] {
                let current = relationships.first {
                    $0.fromSimID == fromSimID && $0.toSimID == toSimID
                }?.value ?? 50
                let raised = min(100, current + gainPerConversation)
                guard raised > current else {
                    continue
                }
                commands.append(
                    .setRelationship(
                        try SimRelationship(from: fromSimID, to: toSimID, value: raised)
                    )
                )
            }
        }
        return commands
    }
}

/// One friendship milestone for one directed relationship.
struct SocialMilestone: Equatable {
    enum Kind: Equatable {
        case madeFriend
        case madeBestFriend
        case lostFriend
        case lostBestFriend
    }

    let kind: Kind
    let fromSimID: SimID
    let toSimID: SimID

    /// The game event the example reports to wants and fears.
    var eventID: String {
        switch kind {
        case .madeFriend: "friend-made"
        case .madeBestFriend: "best-friend-made"
        case .lostFriend: "friend-lost"
        case .lostBestFriend: "best-friend-lost"
        }
    }

    /// Whether the milestone becomes a memory. Losing a friend only reports an
    /// event for a fear.
    var recordsMemory: Bool {
        switch kind {
        case .madeFriend, .madeBestFriend: true
        case .lostFriend, .lostBestFriend: false
        }
    }

    /// How a memory describes the milestone.
    var memoryPhrase: String {
        switch kind {
        case .madeFriend, .lostFriend: "befriending"
        case .madeBestFriend, .lostBestFriend: "becoming best friends with"
        }
    }
}
