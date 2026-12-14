import MotiveEngine

/// A specific Sim or item that a want or fear refers to.
public enum WantFearTarget: Equatable, Sendable {
    /// A specific Sim in the game world.
    case sim(SimID)

    /// A specific placed item in the game world.
    case item(ItemInstanceID)
}

/// An invalid target assignment for a want or fear.
public enum WantFearTargetError: Error, Equatable, Sendable {
    /// The trigger cannot match this kind of target.
    case incompatibleTarget(wantFearID: WantFearID, target: WantFearTarget)
}
