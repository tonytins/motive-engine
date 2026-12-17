# ``MotiveEngine/SimulationEvent``

## Topics

### Sims

- ``motivesChanged(simID:motives:)``
- ``actionChanged(simID:action:)``
- ``positionChanged(simID:from:to:)``
- ``currentLotChanged(simID:from:to:)``
- ``relationshipChanged(from:to:previous:current:)``

### Buffs

- ``buffsApplied(simID:effects:)``
- ``timedBuffApplied(simID:buff:)``
- ``timedBuffExpired(simID:buffID:)``

### Script Health

- ``interactionCoolingDown(_:failureCount:seconds:)``
- ``scriptDisabled(_:)``
- ``interactionDisabled(_:)``
- ``packDisabled(_:reason:)``
- ``interactionEnabled(_:)``
- ``packEnabled(_:)``
