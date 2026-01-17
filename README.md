# PhilanthropyDAO

Philanthropic governance contract for charitable fund allocation using donor-weighted voting and impact measurement oracles for transparent giving.

## Overview

PhilanthropyDAO is a decentralized autonomous organization built on the Stacks blockchain using Clarity smart contracts. It enables transparent, community-driven allocation of charitable funds through a donor-weighted voting system. The platform incorporates impact measurement oracles to track and verify the real-world effectiveness of funded projects.

## Features

### Donor-Weighted Voting
- Voting power is calculated using the square root of donation amounts (quadratic funding inspired)
- Promotes more equitable governance by reducing plutocratic influence
- Cumulative voting weight for repeat donors

### Charitable Project Proposals
- Any donor can submit charitable project proposals
- Projects include name, description, beneficiary address, and funding goals
- Automatic voting period of approximately 1 week (1,008 blocks)

### Transparent Governance
- 30% quorum threshold for valid voting outcomes
- Clear project lifecycle: voting -> approved/rejected -> funded -> completed
- On-chain tracking of all votes and funding decisions

### Impact Measurement
- Designated oracle for recording project impact scores (0-100 scale)
- Impact efficiency calculations comparing funding to outcomes
- Complete transparency on charitable effectiveness

### Treasury Management
- Secure STX treasury managed by the DAO
- Owner-controlled fund disbursement to approved projects
- Emergency withdrawal capability for contract migration

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Minimum Donation | 1 STX (1,000,000 microSTX) |
| Voting Duration | 1,008 blocks (~1 week) |
| Quorum Percentage | 30% |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ALREADY-DONOR | Address is already registered as donor |
| u102 | ERR-NOT-DONOR | Caller is not a registered donor |
| u103 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u104 | ERR-PROJECT-NOT-FOUND | Project ID does not exist |
| u105 | ERR-PROJECT-NOT-ACTIVE | Project is not in active state |
| u106 | ERR-ALREADY-VOTED | Donor has already voted on this project |
| u107 | ERR-VOTING-CLOSED | Voting period has ended |
| u108 | ERR-INSUFFICIENT-FUNDS | Treasury has insufficient balance |
| u109 | ERR-INVALID-ORACLE | Caller is not the designated oracle |
| u110 | ERR-PROJECT-NOT-FUNDED | Project has not been funded |
| u111 | ERR-IMPACT-ALREADY-RECORDED | Impact score already recorded |
| u112 | ERR-WITHDRAWAL-FAILED | Withdrawal transaction failed |
| u113 | ERR-VOTING-ACTIVE | Voting period is still active |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/PhilanthropyDAO.git
cd PhilanthropyDAO
```

2. Install dependencies:
```bash
cd PhilanthropyDAO_contract
npm install
```

3. Verify the contract:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Making a Donation

Donate STX to the DAO treasury and receive voting weight:

```clarity
;; Donate 10 STX to become a donor
(contract-call? .PhilanthropyDAO donate u10000000)
```

### Creating a Project Proposal

Submit a new charitable project for community voting:

```clarity
;; Create a project proposal
(contract-call? .PhilanthropyDAO create-project
    "Clean Water Initiative"
    "Provide clean water access to rural communities in need"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; beneficiary
    u50000000)  ;; 50 STX funding goal
```

### Voting on a Project

Cast your donor-weighted vote:

```clarity
;; Vote in support of project ID 0
(contract-call? .PhilanthropyDAO vote u0 true)

;; Vote against project ID 1
(contract-call? .PhilanthropyDAO vote u1 false)
```

### Finalizing Voting

After the voting period ends, finalize the results:

```clarity
;; Finalize voting for project ID 0
(contract-call? .PhilanthropyDAO finalize-voting u0)
```

### Reading Project Information

Query project details and voting status:

```clarity
;; Get project details
(contract-call? .PhilanthropyDAO get-project u0)

;; Get voting status
(contract-call? .PhilanthropyDAO get-voting-status u0)

;; Check treasury balance
(contract-call? .PhilanthropyDAO get-treasury-balance)
```

## Contract Functions Documentation

### Public Functions

#### donate
```clarity
(define-public (donate (amount uint)))
```
Donate STX to the DAO treasury. Voting weight is calculated as the square root of the donation amount.

**Parameters:**
- `amount`: Amount in microSTX (minimum 1,000,000 = 1 STX)

**Returns:** `{ donated: uint, weight: uint }`

---

#### create-project
```clarity
(define-public (create-project
    (name (string-ascii 64))
    (description (string-ascii 256))
    (beneficiary principal)
    (funding-goal uint)))
```
Create a new charitable project proposal. Only registered donors can create projects.

**Parameters:**
- `name`: Project name (max 64 characters)
- `description`: Project description (max 256 characters)
- `beneficiary`: Address to receive funds if approved
- `funding-goal`: Target funding amount in microSTX

**Returns:** Project ID (uint)

---

#### vote
```clarity
(define-public (vote (project-id uint) (support bool)))
```
Cast a donor-weighted vote on a project during the voting period.

**Parameters:**
- `project-id`: ID of the project to vote on
- `support`: `true` for approval, `false` for rejection

**Returns:** `{ project-id: uint, weight: uint, support: bool }`

---

#### finalize-voting
```clarity
(define-public (finalize-voting (project-id uint)))
```
Finalize voting after the voting period ends. Sets project status to "approved" or "rejected" based on votes and quorum.

**Parameters:**
- `project-id`: ID of the project to finalize

**Returns:** Final status string

---

#### fund-project
```clarity
(define-public (fund-project (project-id uint) (amount uint)))
```
Transfer funds from treasury to an approved project's beneficiary. Owner only.

**Parameters:**
- `project-id`: ID of the approved project
- `amount`: Amount to fund in microSTX

**Returns:** `{ funded: uint, remaining-goal: uint }`

---

#### set-impact-oracle
```clarity
(define-public (set-impact-oracle (oracle principal)))
```
Set the address of the impact measurement oracle. Owner only.

**Parameters:**
- `oracle`: Principal address of the oracle

**Returns:** Oracle address

---

#### record-impact
```clarity
(define-public (record-impact (project-id uint) (score uint)))
```
Record the impact score for a funded project. Oracle only.

**Parameters:**
- `project-id`: ID of the funded project
- `score`: Impact score (0-100 scale)

**Returns:** `{ project-id: uint, impact-score: uint }`

---

#### emergency-withdraw
```clarity
(define-public (emergency-withdraw (amount uint) (recipient principal)))
```
Emergency withdrawal from treasury for contract migration. Owner only.

**Parameters:**
- `amount`: Amount to withdraw in microSTX
- `recipient`: Address to receive funds

**Returns:** Amount withdrawn

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-donor` | Get donor information | Optional donor data |
| `get-project` | Get project details | Optional project data |
| `get-vote` | Get a donor's vote on a project | Optional vote data |
| `get-treasury-balance` | Get current treasury balance | uint |
| `get-total-weight` | Get total donation weight | uint |
| `get-project-count` | Get number of projects created | uint |
| `get-impact-oracle` | Get impact oracle address | Optional principal |
| `check-is-donor` | Check if address is a donor | bool |
| `get-voting-status` | Get detailed voting status | Voting status object |
| `get-impact-efficiency` | Calculate impact per STX spent | uint |

## Deployment Guide

### Local Development

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or create a testnet configuration.

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Configure mainnet deployment settings.

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify the contract on the Stacks Explorer.

## Project Lifecycle

```
1. DONATION
   Donor sends STX -> Receives voting weight

2. PROPOSAL
   Donor creates project -> Status: "voting"

3. VOTING PERIOD
   Donors cast weighted votes -> ~1 week duration

4. FINALIZATION
   Voting ends -> Status: "approved" or "rejected"

5. FUNDING
   Owner funds approved project -> Status: "funded"

6. IMPACT RECORDING
   Oracle records impact score -> Status: "completed"
```

## Security Notes

### Access Controls
- **Owner Functions**: `fund-project`, `set-impact-oracle`, `emergency-withdraw` are restricted to the contract deployer
- **Donor Functions**: `create-project` and `vote` require prior donation
- **Oracle Functions**: `record-impact` is restricted to the designated impact oracle

### Important Considerations

1. **Contract Owner**: The deploying address becomes the permanent contract owner with administrative privileges. Ensure this address is properly secured.

2. **Oracle Trust**: The impact measurement system relies on a trusted oracle. Select a reputable, independent entity for impact verification.

3. **Voting Weight Calculation**: Uses square root (quadratic) to prevent large donors from having disproportionate influence, but does not prevent sybil attacks entirely.

4. **Treasury Security**: All donated STX is held by the contract. The `emergency-withdraw` function exists for migration purposes but should be used cautiously.

5. **No Upgradeability**: Clarity contracts are immutable once deployed. Thoroughly test before mainnet deployment.

6. **Minimum Donation**: Set at 1 STX to prevent dust attacks while remaining accessible.

7. **Quorum Requirements**: 30% quorum threshold prevents decisions with low participation.

### Audit Recommendations

Before deploying to mainnet with significant funds:
- Conduct a professional smart contract audit
- Perform extensive testnet testing
- Implement monitoring for contract events
- Consider a bug bounty program

## Project Structure

```
PhilanthropyDAO/
├── README.md
├── .gitignore
└── PhilanthropyDAO_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── PhilanthropyDAO.clar
    ├── settings/
    └── tests/
```

## Contributing

Contributions are welcome. Please follow these steps:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Submit a pull request

## License

This project is open source. See the LICENSE file for details.

## Support

For questions and support, please open an issue on the GitHub repository.
