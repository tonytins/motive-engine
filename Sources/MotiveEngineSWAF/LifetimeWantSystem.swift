import MotiveEngine

/// Pure operations over one Sim's selected lifetime want.
public enum LifetimeWantSystem {
    /// Selects or replaces the Sim's lifetime want.
    ///
    /// The game decides when replacement is allowed and may select any
    /// catalog definition, whether or not its tags recommend it. All matching
    /// memories already in the history count toward the selected goal.
    ///
    /// - Parameters:
    ///   - id: The lifetime-want definition to select.
    ///   - target: An optional Sim or item that matching memories must refer to.
    ///   - state: The Sim's current SWAF state.
    ///   - catalog: The available SWAF definitions.
    /// - Returns: The updated state and any completion event.
    /// - Throws: ``LifetimeWantError/missingDefinition(_:)`` if the
    ///   definition is absent from the catalog.
    public static func select(
        _ id: LifetimeWantID,
        target: WantFearTarget? = nil,
        for state: AspirationState,
        catalog: WantFearCatalog
    ) throws -> LifetimeWantUpdate {
        guard catalog.lifetimeWantDefinition(for: id) != nil else {
            throw LifetimeWantError.missingDefinition(id)
        }
        let selection = LifetimeWantState(definitionID: id, target: target)
        let wasComplete: Bool
        if state.lifetimeWant == selection {
            wasComplete = try progress(of: state, catalog: catalog)?.isComplete == true
        } else {
            wasComplete = false
        }
        var next = state
        next.setLifetimeWant(selection)

        guard !wasComplete,
              let progress = try progress(of: next, catalog: catalog),
              progress.isComplete
        else {
            return LifetimeWantUpdate(state: next)
        }
        return LifetimeWantUpdate(
            state: next,
            events: [.completed(simID: state.simID, lifetimeWantID: id)]
        )
    }

    /// Returns progress computed from the Sim's full memory history, or
    /// `nil` without a selected lifetime want. Memories recorded before
    /// selection count when they match the goal.
    ///
    /// - Parameters:
    ///   - state: The Sim's current SWAF state.
    ///   - catalog: The available SWAF definitions.
    /// - Returns: The selected goal's progress, or `nil` without a selection.
    /// - Throws: ``LifetimeWantError/missingDefinition(_:)`` if a restored
    ///   selection is absent from the catalog.
    public static func progress(
        of state: AspirationState,
        catalog: WantFearCatalog
    ) throws -> LifetimeWantProgress? {
        guard let selection = state.lifetimeWant else {
            return nil
        }
        guard let definition = catalog.lifetimeWantDefinition(for: selection.definitionID) else {
            throw LifetimeWantError.missingDefinition(selection.definitionID)
        }

        let matchingMemoryCount = state.memories.filter { memory in
            guard memory.eventID == definition.eventID else {
                return false
            }
            switch selection.target {
            case nil:
                return true
            case let .sim(simID):
                return memory.relatedSimIDs.contains(simID)
            case let .item(itemID):
                return memory.relatedItemIDs.contains(itemID)
            }
        }.count

        return LifetimeWantProgress(
            definitionID: definition.id,
            matchingMemoryCount: matchingMemoryCount,
            requiredMemoryCount: definition.requiredMemoryCount
        )
    }

    /// Records a memory and reports when it completes the selected goal.
    ///
    /// Progress is always derived from the full memory history; no progress
    /// counters are stored. Use this operation when a game needs completion
    /// events. ``AspirationSystem/recordMemory(_:in:)`` remains available for
    /// recording history without evaluating lifetime goals.
    ///
    /// - Parameters:
    ///   - memory: The notable fact to append.
    ///   - state: The Sim's current SWAF state.
    ///   - catalog: The available SWAF definitions.
    /// - Returns: The updated state and any completion event.
    /// - Throws: ``SWAFMemoryError/duplicateID(_:)`` for a repeated memory ID,
    ///   or ``LifetimeWantError/missingDefinition(_:)`` for a missing
    ///   selection definition.
    public static func recordMemory(
        _ memory: SWAFMemory,
        in state: AspirationState,
        catalog: WantFearCatalog
    ) throws -> LifetimeWantUpdate {
        let previousProgress = try progress(of: state, catalog: catalog)
        let next = try AspirationSystem.recordMemory(memory, in: state)
        let nextProgress = try progress(of: next, catalog: catalog)

        guard previousProgress?.isComplete != true,
              nextProgress?.isComplete == true,
              let selection = next.lifetimeWant
        else {
            return LifetimeWantUpdate(state: next)
        }
        return LifetimeWantUpdate(
            state: next,
            events: [.completed(simID: state.simID, lifetimeWantID: selection.definitionID)]
        )
    }
}
