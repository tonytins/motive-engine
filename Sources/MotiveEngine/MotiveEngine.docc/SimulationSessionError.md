# ``MotiveEngine/SimulationSessionError``

## Topics

### Item Commands

- ``missingItem(_:)``
- ``itemOnDifferentLot(simID:itemInstanceID:)``
- ``interactionNotFound(itemInstanceID:interactionDefinitionID:)``
- ``interactionIneligible(simID:itemInstanceID:reasons:)``
- ``interactionUnreachable(simID:itemInstanceID:)``

### Social Commands

- ``simInteractionOnDifferentLot(actor:target:)``
- ``simInteractionNotFound(targetSimID:interactionDefinitionID:)``
- ``simInteractionIneligible(actor:target:reasons:)``
- ``simInteractionUnreachable(actor:target:)``

### Any Command

- ``missingSim(_:)``
- ``simNotOnLot(_:)``
- ``simAlreadyInteracting(_:)``
- ``noActiveInteraction(_:)``

### Disabled Content

- ``interactionDisabled(_:)``
- ``packDisabled(_:)``

### Creating a Session

- ``simOverlapsBlockingItem(simID:itemInstanceID:)``
- ``terminalActiveAction(_:)``
- ``activeActionItemMissing(simID:itemInstanceID:)``
- ``activeActionOfferMissing(simID:itemInstanceID:)``
- ``activeActionOnDifferentLot(simID:itemInstanceID:)``
- ``simInteractionDefinitionMissingModifier(_:)``
- ``simInteractionDefinitionConflictsWithItem(_:)``
- ``simTargetIdentityConflictsWithItem(_:)``
- ``invalidContentHealth``
