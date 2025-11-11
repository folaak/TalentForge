# TalentForge

A decentralized creator patronage system built on the Stacks blockchain, enabling artists and creators to fund their projects through community support.

## Overview

TalentForge is a smart contract platform that connects creators with patrons in a trustless, transparent way. Artists can launch creative projects with funding goals, and supporters can become patrons by contributing STX tokens. If a project meets its funding quota by the deadline, funds are distributed to the artist. If not, patrons can retrieve their contributions.

## Key Features

- **Decentralized Funding**: No intermediaries between creators and supporters
- **All-or-Nothing Model**: Projects must meet their funding quota or patrons get refunds
- **Time-Bound Campaigns**: Projects have clear deadlines for patronage periods
- **Transparent Fee Structure**: Platform charges a configurable fee (default 2.5%)
- **Artist Control**: Creators can terminate their projects at any time
- **Patron Protection**: Automatic refunds if funding goals aren't met

## How It Works

### For Artists

1. **Create a Project**: Call `forge-project` with your project details
   - Project name (up to 100 characters)
   - Manifesto/description (up to 500 characters)
   - Funding quota (minimum STX needed)
   - Patronage period (in blocks)

2. **Receive Funding**: Patrons contribute STX during the patronage period

3. **Distribute Funds**: After the deadline, if quota is met, call `distribute-funds` to receive payment minus platform fee

4. **Optional**: Terminate project early using `terminate-project`

### For Patrons

1. **Support Projects**: Call `become-patron` with a project ID and STX amount

2. **Track Contributions**: View your patronage amount for any project

3. **Receive Refunds**: If a project doesn't meet its quota, call `retrieve-patronage` after the deadline

## Contract Functions

### Public Functions

#### `forge-project`
Creates a new creative project.

**Parameters:**
- `project-name` (string-ascii 100): Name of the project
- `manifesto` (string-ascii 500): Project description/manifesto
- `funding-quota` (uint): Minimum STX required for project success
- `patronage-period` (uint): Duration in blocks for accepting patronage

**Returns:** Project ID (uint)

**Example:**
```clarity
(contract-call? .talentforge forge-project 
  "My Art Collection" 
  "A series of digital artworks exploring identity"
  u1000000000 
  u1440)
```

#### `become-patron`
Contribute STX to support a project.

**Parameters:**
- `project-id` (uint): ID of the project to support
- `amount` (uint): Amount of STX to contribute

**Returns:** `true` on success

**Requirements:**
- Project must be live
- Must be before cutoff block
- Amount must be greater than 0

#### `distribute-funds`
Distributes funds to artist after successful campaign (artist only).

**Parameters:**
- `project-id` (uint): ID of the project

**Returns:** Amount transferred to artist (uint)

**Requirements:**
- Must be called by project artist
- Patronage period must be ended
- Funding quota must be met
- Funds not already distributed

#### `retrieve-patronage`
Allows patrons to reclaim contributions from failed projects.

**Parameters:**
- `project-id` (uint): ID of the project

**Returns:** Amount retrieved (uint)

**Requirements:**
- Patronage period must be ended
- Funding quota must NOT be met
- Caller must have patronage > 0

#### `terminate-project`
Allows artist to end their project early (artist only).

**Parameters:**
- `project-id` (uint): ID of the project

**Returns:** `true` on success

#### `update-forge-fee`
Updates platform fee (operator only).

**Parameters:**
- `new-fee` (uint): New fee in basis points (max 1000 = 10%)

**Returns:** `true` on success

### Read-Only Functions

#### `get-project`
Retrieves project details.

**Parameters:**
- `project-id` (uint)

**Returns:** Project data or none

#### `get-patronage`
Gets patronage amount for a specific patron and project.

**Parameters:**
- `project-id` (uint)
- `patron` (principal)

**Returns:** Patronage amount (uint)

#### `get-project-index`
Returns the current project count.

**Returns:** Next project ID (uint)

#### `get-forge-fee`
Returns current platform fee.

**Returns:** Fee in basis points (uint)

#### `is-project-funded`
Checks if project has met its funding quota.

**Parameters:**
- `project-id` (uint)

**Returns:** `true` if funded, `false` otherwise

#### `is-patronage-closed`
Checks if patronage period has ended.

**Parameters:**
- `project-id` (uint)

**Returns:** `true` if closed, `false` otherwise

## Project States

A project progresses through these states:

1. **Active**: `live: true`, before cutoff block
   - Accepting patronage contributions

2. **Ended - Successful**: After cutoff block, quota met
   - Artist can call `distribute-funds`
   - Patrons cannot retrieve funds

3. **Ended - Failed**: After cutoff block, quota not met
   - Patrons can call `retrieve-patronage`
   - Artist cannot distribute funds

4. **Terminated**: `live: false` (artist-initiated)
   - Project ended early by creator

5. **Distributed**: `distributed: true`
   - Funds successfully transferred to artist

## Fee Structure

- Default platform fee: **2.5%** (250 basis points)
- Maximum allowed fee: **10%** (1000 basis points)
- Fee is deducted only when funds are distributed to artists
- Remaining funds go directly to the project creator

**Example:**
- Funding quota: 100 STX
- Funds gathered: 100 STX
- Platform fee (2.5%): 2.5 STX
- Artist receives: 97.5 STX

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-operator-only` | Action requires operator privileges |
| u101 | `err-project-not-found` | Project ID doesn't exist |
| u102 | `err-project-exists` | Project already exists |
| u103 | `err-patronage-ended` | Patronage period has ended |
| u104 | `err-patronage-ongoing` | Patronage period still active |
| u105 | `err-quota-not-met` | Funding quota not reached |
| u106 | `err-invalid-parameter` | Invalid input parameter |
| u107 | `err-access-denied` | Insufficient permissions |
| u108 | `err-already-distributed` | Funds already distributed |
| u109 | `err-no-patronage` | No patronage found for caller |

## Security Considerations

- **All-or-Nothing Funding**: Ensures artists only receive funds if minimum support is met
- **Timelock Protection**: Patronage periods prevent premature fund distribution
- **Access Control**: Only artists can distribute their project funds
- **Immutable Contributions**: Patronage amounts are locked during active campaigns
- **Operator Controls**: Platform fee changes restricted to forge operator
- **No Reentrancy**: Uses `stx-transfer?` which prevents reentrancy attacks

## Block Time Reference

Stacks blocks are mined approximately every 10 minutes. Use this for planning patronage periods:

- 1 hour ≈ 6 blocks
- 1 day ≈ 144 blocks
- 1 week ≈ 1,008 blocks
- 30 days ≈ 4,320 blocks

## Development

### Testing Scenarios

1. **Successful Campaign**
   - Create project with reasonable quota
   - Add multiple patrons
   - Wait for cutoff block
   - Distribute funds

2. **Failed Campaign**
   - Create project with high quota
   - Add some patronage (below quota)
   - Wait for cutoff block
   - Patrons retrieve contributions

3. **Early Termination**
   - Create project
   - Artist terminates before deadline
   - Verify no new patronage accepted

4. **Fee Updates**
   - Operator updates fee
   - Verify new projects use updated fee

## Example Usage Flow

```clarity
;; Artist creates a project (30-day campaign)
(contract-call? .talentforge forge-project 
  "Digital Art Series"
  "10 unique pieces exploring nature and technology"
  u50000000000  ;; 50,000 STX funding goal
  u4320)         ;; ~30 days

;; Patron 1 contributes
(contract-call? .talentforge become-patron u0 u10000000000)

;; Patron 2 contributes
(contract-call? .talentforge become-patron u0 u15000000000)

;; Patron 3 contributes
(contract-call? .talentforge become-patron u0 u25000000000)

;; After 30 days, artist distributes funds
(contract-call? .talentforge distribute-funds u0)
;; Artist receives: 48,750 STX (97.5%)
;; Platform receives: 1,250 STX (2.5%)
```