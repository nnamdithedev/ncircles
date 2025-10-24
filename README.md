# Nexus Circles - Peer Trust Lending Network

A decentralized lending platform on Stacks blockchain that enables community-driven lending circles with built-in reputation tracking and facilitator governance.

## What is Nexus Circles?

Nexus Circles reimagines traditional community lending models for the blockchain era. By creating trust-based lending circles, members can access funds from their community without traditional credit checks or institutional intermediaries. Each circle operates autonomously with its own facilitator, rules, and membership requirements.

## Key Concepts

### Lending Circles
Self-governed groups where members pool deposits and access loans based on community trust and facilitator approval.

### Facilitators
Trusted community members who manage circle operations, approve memberships, and review loan applications.

### Entry Deposits
Required contribution from each member that builds the circle's lending pool and demonstrates commitment.

### Loan Ceilings
Maximum borrowing limit per request, ensuring fair access and protecting pool solvency.

## Core Functions

### Network Administration

#### `boot-network`
Initializes the Nexus Circles platform. One-time operation by admin.

```clarity
(contract-call? .nexus-circles boot-network)
```

**Authorization**: Admin only  
**Returns**: `(ok true)`  
**Throws**: `err-admin-required`, `err-network-live`

---

### Circle Lifecycle

#### `form-circle`
Establish a new lending circle with custom parameters.

```clarity
(contract-call? .nexus-circles form-circle
  "Community Development Circle"
  u2000000    ;; 2 STX entry deposit
  u1000000    ;; 1 STX max loan
  'ST1FACIL... ;; facilitator address
  u105120)    ;; ~2 year duration
```

**Parameters**:
- `circle-name`: Descriptive name (max 50 characters)
- `entry-deposit`: STX required to join
- `loan-ceiling`: Maximum loan amount per application
- `facilitator`: Address of circle manager
- `cycle-duration`: Time window for circle operations (blocks)

**Returns**: `(ok circle-id)`  
**Validation**:
- Network must be active
- Name cannot be empty
- Entry deposit must be positive
- Loan ceiling must exceed entry deposit
- Facilitator cannot be circle creator
- Duration must be positive

---

### Membership Management

#### `request-membership`
Apply to join a lending circle by submitting the entry deposit.

```clarity
(contract-call? .nexus-circles request-membership u1)
```

**Parameters**:
- `circle-id`: Target circle identifier

**Effects**:
- Transfers entry deposit from caller to contract
- Creates activity record for facilitator review

**Returns**: `(ok true)`  
**Throws**: `err-balance-low` if insufficient STX

#### `grant-membership`
Facilitator approves a membership application.

```clarity
(contract-call? .nexus-circles grant-membership u1 'ST1BORROWER...)
```

**Parameters**:
- `circle-id`: Circle identifier
- `borrower`: Applicant address to approve

**Effects**:
- Adds borrower to circle's member list
- Credits entry deposit to pool balance
- Records membership grant

**Authorization**: Facilitator only  
**Returns**: `(ok true)`  
**Constraints**: Maximum 200 members per circle

---

### Loan Operations

#### `apply-for-loan`
Submit a loan request to your circle.

```clarity
(contract-call? .nexus-circles apply-for-loan u1 u500000)
```

**Parameters**:
- `circle-id`: Your circle identifier
- `loan-amount`: Requested STX amount

**Requirements**:
- Must be circle member
- Amount cannot exceed loan ceiling
- Within circle's active cycle duration
- Network must be operational

**Returns**: `(ok loan-id)`  
**Creates**: Loan application with "pending" status

#### `decide-on-loan`
Facilitator reviews and approves/rejects loan applications.

```clarity
;; Approve loan
(contract-call? .nexus-circles decide-on-loan u1 true)

;; Reject loan
(contract-call? .nexus-circles decide-on-loan u1 false)
```

**Parameters**:
- `loan-id`: Application identifier
- `approve`: Decision (true = approve, false = reject)

**Approval effects**:
- Deducts loan amount from pool
- Transfers STX to borrower
- Updates status to "approved"
- Records transaction

**Rejection effects**:
- Updates status to "rejected"
- Records decision

**Authorization**: Facilitator only  
**Time constraint**: Must decide within cycle duration after application  
**Returns**: `(ok true)`

---

### Governance

#### `hand-over-facilitation`
Transfer facilitator role to another address.

```clarity
(contract-call? .nexus-circles hand-over-facilitation 
  u1 
  'ST1NEWFACIL...)
```

**Parameters**:
- `circle-id`: Circle identifier
- `new-facilitator`: Address receiving facilitator role

**Authorization**: Current facilitator only  
**Returns**: `(ok true)`  
**Note**: Use for succession planning or conflict resolution

---

### Data Queries

#### `query-circle`
Retrieve complete circle information.

```clarity
(contract-call? .nexus-circles query-circle u1)
```

**Returns**: Circle data including:
- `circle-name`: Circle identifier
- `pool-balance`: Available lending funds
- `entry-deposit`: Join requirement
- `loan-ceiling`: Maximum loan size
- `borrowers`: Member list
- `facilitator`: Current manager
- `cycle-duration`: Operation timeframe
- `started-at`: Creation timestamp

#### `query-loan`
Get loan application details.

```clarity
(contract-call? .nexus-circles query-loan u1)
```

**Returns**: Application data including:
- `circle-id`: Associated circle
- `borrower`: Applicant address
- `loan-amount`: Requested amount
- `approval-status`: "pending", "approved", or "rejected"
- `applied-at`: Submission timestamp

#### `query-record`
Access activity history entry.

```clarity
(contract-call? .nexus-circles query-record u1)
```

**Returns**: Activity log with operation details

#### `total-records`
Get count of all recorded activities.

```clarity
(contract-call? .nexus-circles total-records)
```

**Returns**: `(ok record-count)`

---

## Error Reference

| Code | Constant | Meaning |
|------|----------|---------|
| u100 | err-admin-required | Admin privileges needed |
| u101 | err-network-live | Network already initialized |
| u102 | err-network-offline | Network not yet active |
| u103 | err-circle-missing | Circle ID does not exist |
| u104 | err-balance-low | Insufficient funds |
| u105 | err-outsider | Not a circle member |
| u106 | err-loan-missing | Loan application not found |
| u107 | err-name-empty | Circle name required |
| u108 | err-deposit-invalid | Invalid entry deposit amount |
| u109 | err-cap-invalid | Loan ceiling misconfigured |
| u110 | err-id-invalid | Invalid identifier |
| u111 | err-loan-invalid | Invalid loan amount |
| u112 | err-not-facilitator | Facilitator authorization required |
| u113 | err-facilitator-invalid | Invalid facilitator assignment |
| u114 | err-record-missing | Activity record not found |
| u115 | err-deadline-passed | Operation window expired |
| u116 | err-duration-invalid | Invalid cycle duration |

---

## Workflow Example

```clarity
;; Step 1: Admin boots network
(contract-call? .nexus-circles boot-network)
;; => (ok true)

;; Step 2: Alice creates a micro-loan circle
(contract-call? .nexus-circles form-circle
  "Village Micro-Loans"
  u1000000
  u750000
  'ST1BOB...
  u52560)
;; => (ok u1)

;; Step 3: Carol requests membership
(contract-call? .nexus-circles request-membership u1)
;; => (ok true) - 1 STX transferred

;; Step 4: Bob (facilitator) grants Carol access
(contract-call? .nexus-circles grant-membership u1 'ST1CAROL...)
;; => (ok true)

;; Step 5: Carol applies for loan
(contract-call? .nexus-circles apply-for-loan u1 u500000)
;; => (ok u1)

;; Step 6: Bob reviews and approves
(contract-call? .nexus-circles decide-on-loan u1 true)
;; => (ok true) - 0.5 STX sent to Carol

;; Step 7: Query circle status
(contract-call? .nexus-circles query-circle u1)
;; => Circle data with updated pool balance
```

---

## Use Cases

### 1. **Rotating Savings and Credit Associations (ROSCAs)**
Traditional community savings groups can operate transparently on-chain with automated record-keeping.

### 2. **Microfinance Communities**
Enable peer-to-peer lending in underbanked regions with mobile wallet access to Stacks.

### 3. **Worker Cooperatives**
Members pool resources for equipment purchases, emergency funds, or business expansion.

### 4. **Student Lending Circles**
College communities create mutual aid networks for tuition, books, or living expenses.

### 5. **Diaspora Remittance Groups**
Immigrant communities organize lending circles for major purchases or crisis support.

### 6. **Creative Guilds**
Artists and creators fund projects, equipment, or exhibitions through trusted peer networks.

---

## Design Philosophy

### Trust Over Collateral
Unlike DeFi protocols requiring over-collateralization, Nexus Circles relies on social trust and facilitator judgment—mirroring successful offline lending models.

### Community Sovereignty
Each circle operates independently with its own rules, membership criteria, and governance structure.

### Transparency by Default
All activities are recorded on-chain, creating accountability without requiring external audits.

### Facilitator Model
Designated facilitators provide human judgment for membership and loan decisions, balancing automation with community wisdom.

---

## Security Model

**Two-Phase Membership**: Deposit submission and facilitator approval prevent unauthorized fund access.

**Time-Bound Operations**: Cycle durations ensure circles don't remain indefinitely active, encouraging regular review.

**Per-Request Limits**: Loan ceilings prevent pool depletion from single applications.

**Activity Logging**: Complete audit trail enables dispute resolution and reputation building.

**Facilitator Checks**: All administrative actions require facilitator authorization with validation.

---

## Technical Specifications

- **Language**: Clarity (Stacks blockchain)
- **Max Members per Circle**: 200
- **Time Units**: Block height
- **Currency**: STX (Stacks native token)
- **Storage**: On-chain maps (circles, loans, records)

---

## Integration Guide

### For DApps

```javascript
// Example using @stacks/transactions
import { openContractCall } from '@stacks/connect';

// Join a circle
await openContractCall({
  contractAddress: 'ST1...',
  contractName: 'nexus-circles',
  functionName: 'request-membership',
  functionArgs: [uintCV(1)],
  network: 'mainnet'
});
```

### For Wallets

Nexus Circles integrates with any Stacks-compatible wallet supporting contract calls and STX transfers.