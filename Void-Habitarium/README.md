# Space Colony Builder Smart Contract

## Overview

The Space Colony Builder is a Clarity smart contract designed for managing space colonization missions on the Stacks blockchain. It allows astronauts to enlist, start missions, track construction progress, and earn rewards based on their contributions to building colony modules.

## Features

- Astronaut registration and management
- Mission creation and tracking
- Construction progress logging
- Token-based reward system (Stardust Tokens)
- Pioneer tier system based on achievements
- Insignia awards for completed missions
- Wage redemption for accomplished missions
- Administrative controls for resource management

## Contract Structure

### Data Variables

- `station-commander`: The principal address with administrative privileges
- `resource-vault`: Total resources available for wage payments
- `astronaut-roster`: Count of enlisted astronauts

### Data Maps

- `space-astronauts`: Stores astronaut profile data including tokens, shifts, tier, and mission stats
- `colony-missions`: Tracks individual mission details and progress
- `pioneer-insignias`: Records achievement badges earned by astronauts

## Public Functions

### enlist-as-astronaut

Registers a new astronaut in the colony system.

```clarity
(enlist-as-astronaut)
```

**Returns**: `(ok true)` on successful registration

**Errors**:
- `ERR-ASTRONAUT-EXISTS (u101)`: Astronaut already registered

### begin-colony-mission

Starts a new construction mission for the calling astronaut.

```clarity
(begin-colony-mission (module-target uint) (expiry-time uint) (sector (string-ascii 20)))
```

**Parameters**:
- `module-target`: Number of modules to be built
- `expiry-time`: Unix timestamp when mission expires
- `sector`: Name of the colony sector (max 20 characters)

**Returns**: Mission ID

**Errors**:
- `ERR-ASTRONAUT-NOT-FOUND (u102)`: Astronaut not registered
- `ERR-INVALID-QUOTA (u103)`: Invalid parameters

### submit-module-progress

Logs construction progress for an active mission.

```clarity
(submit-module-progress (mission-id uint) (modules-count uint))
```

**Parameters**:
- `mission-id`: ID of the mission to update
- `modules-count`: Number of modules built in this submission

**Returns**: Object with build progress, completion status, and total tokens earned

**Errors**:
- `ERR-ASTRONAUT-NOT-FOUND (u102)`: Astronaut not registered
- `ERR-INVALID-CONSTRUCTION (u106)`: Invalid module count
- `ERR-INVALID-MISSION (u107)`: Mission not found or invalid
- `ERR-INVALID-QUOTA (u103)`: Mission already completed or expired

### redeem-mission-wages

Claims wages for a completed mission.

```clarity
(redeem-mission-wages (mission-id uint))
```

**Parameters**:
- `mission-id`: ID of the completed mission

**Returns**: Amount of wages redeemed

**Errors**:
- `ERR-ASTRONAUT-NOT-FOUND (u102)`: Astronaut not registered
- `ERR-INVALID-MISSION (u107)`: Mission not found
- `ERR-INVALID-QUOTA (u103)`: Mission not completed
- `ERR-VAULT-EMPTY (u104)`: Insufficient funds in vault

## Read-Only Functions

### get-astronaut-record

Retrieves complete profile data for an astronaut.

```clarity
(get-astronaut-record (astronaut principal))
```

### get-mission-details

Retrieves detailed information about a specific mission.

```clarity
(get-mission-details (astronaut principal) (mission-id uint))
```

### get-astronaut-insignias

Returns list of insignias earned by an astronaut.

```clarity
(get-astronaut-insignias (astronaut principal))
```

### get-colony-statistics

Returns overall colony statistics.

```clarity
(get-colony-statistics)
```

## Administrative Functions

### replenish-resource-vault

Adds resources to the wage payment vault. Only callable by station commander.

```clarity
(replenish-resource-vault (amount uint))
```

**Errors**:
- `ERR-COMMANDER-ONLY (u100)`: Caller is not the station commander
- `ERR-INVALID-ALLOCATION (u105)`: Invalid amount

### appoint-new-commander

Transfers commander role to a new principal. Only callable by current commander.

```clarity
(appoint-new-commander (new-commander principal))
```

**Errors**:
- `ERR-COMMANDER-ONLY (u100)`: Caller is not the station commander or trying to appoint self

## Reward System

### Stardust Tokens

- Earned by submitting module progress
- 10 tokens per module built
- Determines pioneer tier level

### Pioneer Tiers

- Tier level calculated as: `1 + (total_tokens / 1000)`
- Higher tiers indicate more experienced astronauts

### Wages

- Calculated based on mission quota: `(module_target / 100) * 100`
- Paid from resource vault upon mission completion
- Tracked separately from stardust tokens

### Insignias

- Awarded when mission quota is met
- Named after the mission sector
- Maximum 10 insignias per astronaut

## Error Codes

- `u100`: Commander-only function
- `u101`: Astronaut already exists
- `u102`: Astronaut not found
- `u103`: Invalid quota or parameters
- `u104`: Resource vault empty
- `u105`: Invalid allocation
- `u106`: Invalid construction data
- `u107`: Invalid mission

## Usage Example

```clarity
;; 1. Enlist as astronaut
(contract-call? .space-colony enlist-as-astronaut)

;; 2. Start a mission
(contract-call? .space-colony begin-colony-mission u1000 u1735000000 "Alpha-Sector")

;; 3. Submit progress
(contract-call? .space-colony submit-module-progress u1 u500)

;; 4. Complete mission and redeem wages
(contract-call? .space-colony redeem-mission-wages u1)
```

## Security Considerations

- Only the station commander can manage the resource vault
- Missions cannot be modified after completion
- Expired missions cannot accept new progress submissions
- Wage redemption requires mission completion and sufficient vault funds