# GuildQuest Smart Contract

> A decentralized quest system for adventurers seeking glory and gold using real sBTC on the Stacks blockchain.

## 🗡️ Overview

GuildQuest is a smart contract that creates a fantasy-themed marketplace for tasks and services. "Patrons" can post quests with sBTC rewards, and "adventurers" can complete these quests to earn real cryptocurrency. Think of it as a gamified freelance platform where quest-givers deposit sBTC rewards that are automatically distributed upon quest completion.

## 🏰 Features

- **Quest Creation**: Post quests with custom sBTC rewards and deadlines
- **Automatic Payments**: Smart contract handles secure sBTC transfers upon completion
- **Quest Management**: Track, cancel, and expire quests automatically
- **Fantasy Theming**: Immersive lore system with patrons, adventurers, and guild boards
- **Indexing**: Efficient quest lookup by patron or adventurer
- **Time-Based Expiry**: Quests automatically expire after specified duration

## 🎮 Core Concepts

### Roles
- **Patron**: Quest giver who posts quests and pays rewards
- **Adventurer**: Quest taker who completes tasks for sBTC rewards
- **Guild Master**: Contract deployer (for future upgrades)

### Quest Lifecycle
1. **Available** - Quest is posted and can be completed
2. **Completed** - Quest finished, sBTC reward transferred
3. **Cancelled** - Quest cancelled by patron before completion
4. **Time-Expired** - Quest deadline passed without completion

## 🛠️ Installation & Deployment

### Prerequisites
- Stacks blockchain testnet/mainnet access
- Clarinet CLI for testing
- sBTC tokens for quest rewards

### Deployment
```bash
# Clone and test the contract
clarinet new guildquest-project
cd guildquest-project
# Copy GuildQuest.clar to contracts/
clarinet check
clarinet test
clarinet deploy
```

## 📖 API Reference

### Read-Only Functions

#### `get-quest(quest-id: uint)`
Retrieves complete quest details by ID.

**Returns**: `(response quest-data (uint))`

#### `get-patron-quests(patron: principal)`
Gets all quest IDs created by a specific patron.

**Returns**: `(response (list uint) (uint))`

#### `get-adventurer-quests(adventurer: principal)`
Gets all quest IDs assigned to a specific adventurer.

**Returns**: `(response (list uint) (uint))`

#### `get-next-quest-id()`
Returns the next available quest ID.

**Returns**: `(response uint (uint))`

#### `check-quest-expired(quest-id: uint)`
Checks if a quest has expired but hasn't been marked as such.

**Returns**: `(response bool (uint))`

### Public Functions

#### `issue-quest(gold-reward: uint, duration: uint, lore: (optional string-ascii))`
Creates a new quest on the guild board.

**Parameters:**
- `gold-reward`: sBTC amount to reward (in satoshis)
- `duration`: Quest duration in blocks (~10 min/block)
- `lore`: Optional quest description (max 256 chars)

**Returns**: `(response uint (uint))` - Quest ID if successful

**Example:**
```clarity
(contract-call? .guildquest issue-quest 
    u100000000  ;; 1 sBTC reward
    u144        ;; 24 hour deadline 
    (some "Retrieve the lost artifact from the ancient ruins"))
```

#### `complete-quest(quest-id: uint)`
Completes a quest and transfers the sBTC reward to the adventurer.

**Parameters:**
- `quest-id`: ID of the quest to complete

**Returns**: `(response uint (uint))`

**Requirements:**
- Caller must have sufficient sBTC balance
- Quest must be available and not expired
- Automatically transfers reward to adventurer

#### `cancel-quest(quest-id: uint)`
Cancels an available quest (patron only).

**Parameters:**
- `quest-id`: ID of the quest to cancel

**Returns**: `(response uint (uint))`

**Requirements:**
- Caller must be the quest patron
- Quest must be available

#### `mark-quest-expired(quest-id: uint)`
Marks an expired quest as such (can be called by anyone).

**Parameters:**
- `quest-id`: ID of the expired quest

**Returns**: `(response uint (uint))`

#### `get-multiple-quests(quest-ids: (list uint))`
Batch retrieval of multiple quests (max 20).

**Parameters:**
- `quest-ids`: List of quest IDs to retrieve

**Returns**: `(response (list (optional quest-data)) (uint))`

## 🎯 Usage Examples

### Creating a Quest
```clarity
;; Post a coding quest with 0.5 sBTC reward, 7 day deadline
(contract-call? .guildquest issue-quest 
    u50000000
    u1008  ;; ~7 days in blocks
    (some "Build a DeFi dashboard with real-time price feeds"))
```

### Completing a Quest
```clarity
;; Complete quest #5 and transfer reward
(contract-call? .guildquest complete-quest u5)
```

### Viewing Available Quests
```clarity
;; Get all quests by a patron
(contract-call? .guildquest get-patron-quests 'ST1234...)

;; Get specific quest details
(contract-call? .guildquest get-quest u1)
```

## 🔐 Security Features

- **Time-based Expiry**: Automatic quest expiration prevents indefinite locks
- **Authorization Checks**: Only patrons can cancel their own quests
- **Input Validation**: Prevents invalid gold amounts and excessive durations
- **sBTC Integration**: Uses official sBTC token contract for security

## ⚠️ Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 200 | ERR-QUEST-EXISTS | Quest already exists |
| 201 | ERR-NOT-AVAILABLE | Quest not available for action |
| 202 | ERR-INSUFFICIENT-GOLD | Insufficient sBTC balance |
| 203 | ERR-NOT-FOUND | Quest not found |
| 204 | ERR-UNAUTHORIZED | Not authorized for this action |
| 205 | ERR-TIME-EXPIRED | Quest deadline has passed |
| 206 | ERR-INVALID-GOLD-AMOUNT | Invalid reward amount |
| 207 | ERR-EMPTY-LORE | Quest description required |
| 208 | ERR-MAX-TIME-EXCEEDED | Duration exceeds maximum allowed |

## 🎲 Events

The contract emits events for tracking and indexing:

```clarity
;; Quest created
{event: "quest-issued", quest-id: uint, patron: principal, gold-reward: uint}

;; Quest completed
{event: "quest-completed", quest-id: uint, from: principal, to: principal, 
 gold-reward: uint, lore: (optional string)}

;; Quest cancelled
{event: "quest-cancelled", quest-id: uint, patron: principal}

;; Quest expired
{event: "quest-expired", quest-id: uint}
```

## 🚀 Roadmap

### Current Version (1.0.0)
- ✅ Basic quest creation and completion
- ✅ sBTC reward system
- ✅ Time-based expiration
- ✅ Quest indexing

### Future Enhancements
- 🔄 Quest categories and tags
- 🔄 Reputation system for adventurers
- 🔄 Escrow system for large quests
- 🔄 Multi-milestone quests
- 🔄 Quest templates
- 🔄 Fee system for sustainability
