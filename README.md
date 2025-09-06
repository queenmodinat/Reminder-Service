# Reminder Service Smart Contract

A comprehensive decentralized reminder service built on the Stacks blockchain using Clarity smart contracts. This contract allows users to create, manage, and execute time-based reminders with built-in payment processing and notification tracking.

## Features

### Core Functionality
- **Create Reminders**: Set up reminders with custom titles, descriptions, and execution times
- **Execute Reminders**: Automatically trigger reminders when they become due
- **Cancel Reminders**: Cancel active reminders with partial refund (50%)
- **Snooze Reminders**: Extend reminder time by additional blocks
- **Payment System**: Service fee collection and secure fund management

### Security & Validation
- Comprehensive input validation for all user inputs
- Authorization checks for all operations
- Bounds checking for time and fee parameters
- Protection against duplicate executions and unauthorized access

## Contract Structure

### Constants
```clarity
MIN_REMINDER_TIME: u1          // Minimum reminder time
MAX_REMINDER_TIME: u1000000    // Maximum reminder time (blocks from current)
MIN_FEE: u100000              // 0.1 STX minimum service fee
MAX_FEE: u100000000           // 100 STX maximum service fee
```

### Data Storage
- **Reminders Map**: Stores reminder details, status, and metadata
- **User Reminders Map**: Tracks user's reminder IDs and counts
- **Notification Map**: Logs notification history and status

## Public Functions

### `create-reminder`
Creates a new reminder with payment processing.
```clarity
(create-reminder (title (string-ascii 100)) (description (string-ascii 500)) (reminder-time uint))
```
- **Parameters**: Title, description, and target block height
- **Fee**: Current service fee (default 1 STX)
- **Returns**: Reminder ID on success

### `execute-reminder`
Executes a due reminder and logs notification.
```clarity
(execute-reminder (reminder-id uint))
```
- **Authorization**: Any user can execute due reminders
- **Validation**: Checks if reminder is due and not already executed

### `cancel-reminder`
Cancels an active reminder with partial refund.
```clarity
(cancel-reminder (reminder-id uint))
```
- **Authorization**: Only reminder creator
- **Refund**: 50% of paid service fee

### `snooze-reminder`
Extends reminder time by additional blocks.
```clarity
(snooze-reminder (reminder-id uint) (additional-blocks uint))
```
- **Authorization**: Only reminder creator
- **Validation**: Ensures new time is within acceptable bounds

### `update-service-fee` (Owner Only)
Updates the service fee for new reminders.
```clarity
(update-service-fee (new-fee uint))
```

### `withdraw-funds` (Owner Only)
Withdraws collected fees from the contract.
```clarity
(withdraw-funds (amount uint))
```

## Read-Only Functions

### Query Functions
- `get-reminder(reminder-id)`: Retrieve reminder details
- `get-user-reminders(user)`: Get all reminders for a user
- `get-active-reminders(user)`: Get only active reminders for a user
- `is-reminder-due(reminder-id)`: Check if reminder is ready for execution
- `get-service-fee()`: Get current service fee
- `get-contract-balance()`: Get total contract balance

## Usage Examples

### Creating a Reminder
```clarity
;; Create a reminder for block 1000 with 1 STX fee
(contract-call? .reminder-service create-reminder 
  "Doctor Appointment" 
  "Annual checkup at 2pm" 
  u1000)
```

### Executing a Due Reminder
```clarity
;; Execute reminder with ID 1
(contract-call? .reminder-service execute-reminder u1)
```

### Canceling a Reminder
```clarity
;; Cancel reminder with ID 1 (creator only)
(contract-call? .reminder-service cancel-reminder u1)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | User not authorized for action |
| u101 | ERR_REMINDER_NOT_FOUND | Reminder ID doesn't exist |
| u102 | ERR_INVALID_TIME | Invalid or past reminder time |
| u103 | ERR_INSUFFICIENT_PAYMENT | Insufficient funds for operation |
| u104 | ERR_REMINDER_ALREADY_EXECUTED | Reminder already processed |
| u105 | ERR_INVALID_INPUT | Invalid input parameters |
| u106 | ERR_PAYMENT_FAILED | Payment processing failed |

## Deployment

1. Deploy the contract to Stacks testnet/mainnet
2. Set initial service fee (default: 1 STX)
3. Contract owner can manage fees and withdraw funds

## Security Considerations

- All user inputs are validated and sanitized
- Time bounds prevent unreasonable reminder times
- Fee bounds protect against excessive charges
- Authorization checks prevent unauthorized operations
- Emergency pause functionality for critical situations

## Gas Optimization

- Efficient data structures with minimal storage overhead
- Batched operations where possible
- Optimized read-only functions for queries
- Minimal external contract calls

