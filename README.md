# powerpool

A Clarity smart contract system for managing shared community funds for electricity and energy needs, built on the Stacks blockchain.

## Overview

PowerPool enables communities to pool resources for electricity infrastructure, fuel purchases, and energy solutions through a transparent, decentralized smart contract system. Members contribute funds to a shared wallet that releases funds only when predetermined thresholds are met and community consensus is achieved.

## Features

### Core Functionality
- **Shared Wallet Management**: Members deposit STX into a joint smart contract wallet
- **Threshold-Based Release**: Funds are only released when the pool reaches a minimum threshold
- **Tiered Contribution System**: Fair contribution model with three membership tiers
- **Democratic Governance**: Community voting on fund withdrawals
- **Transparent Tracking**: All contributions and withdrawals are recorded on-chain

### Membership Tiers
- **Tier 1**: Minimum 0.1 STX contribution - Basic voting rights
- **Tier 2**: Minimum 0.5 STX contribution - Enhanced voting weight
- **Tier 3**: Minimum 1.0 STX contribution - Premium voting privileges

## Real-World Problem Solving

### Energy Access in Underserved Communities
- **Problem**: Many communities lack reliable electricity infrastructure and struggle with high individual costs for generators, fuel, and solar installations
- **Solution**: Pooled funding enables bulk purchasing power, reducing per-household costs by 30-50%

### Trust and Transparency Issues
- **Problem**: Traditional community funds lack transparency and are vulnerable to mismanagement
- **Solution**: Blockchain-based smart contracts provide immutable records and automated fund management

### Coordination Challenges
- **Problem**: Organizing community energy purchases requires significant coordination overhead
- **Solution**: Automated threshold triggers and voting mechanisms streamline decision-making

## Technical Architecture

### Smart Contract Structure
\`\`\`
powerpool-shared-wallet.clar
├── Member Management
│   ├── join-pool()
│   ├── deposit-funds()
│   └── tier calculation
├── Fund Management
│   ├── threshold tracking
│   ├── balance management
│   └── withdrawal processing
└── Governance
    ├── request-withdrawal()
    ├── vote-on-withdrawal()
    └── execute-withdrawal()
\`\`\`

### Key Functions

#### Member Functions
- `join-pool()`: Register as a community member
- `deposit-funds(amount)`: Contribute STX to the shared pool
- `get-member-info(member)`: View member details and tier status

#### Governance Functions
- `request-withdrawal(amount, reason)`: Propose fund withdrawal for energy needs
- `vote-on-withdrawal(request-id, vote)`: Vote on withdrawal proposals
- `execute-withdrawal(request-id)`: Execute approved withdrawals

#### Administrative Functions
- `set-pool-threshold(amount)`: Adjust minimum pool threshold
- `emergency-withdraw()`: Emergency fund access (owner only)
- `toggle-pool-status()`: Activate/deactivate the pool

## Installation & Setup

### Prerequisites
- [Clarinet 3.x](https://github.com/hirosystems/clarinet)
- [Stacks CLI](https://docs.stacks.co/docs/cli)
- Node.js 16+ (for testing)

### Installation
\`\`\`bash
# Clone the repository
git clone <repository-url>
cd powerpool-clarinet

# Install Clarinet (if not already installed)
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin/

# Initialize the project
clarinet check
\`\`\`

### Testing
\`\`\`bash
# Run all tests
clarinet test

# Run specific test
clarinet test tests/powerpool-shared-wallet_test.clar
\`\`\`

### Deployment
\`\`\`bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (production)
clarinet deploy --mainnet
\`\`\`

## Usage Examples

### Basic Community Setup
```clarity
;; 1. Community members join the pool
(contract-call? .powerpool-shared-wallet join-pool)

;; 2. Members contribute funds
(contract-call? .powerpool-shared-wallet deposit-funds u1000000) ;; 1 STX

;; 3. Request funds for fuel purchase
(contract-call? .powerpool-shared-wallet request-withdrawal u500000 "Generator fuel for school")

;; 4. Members vote on the request
(contract-call? .powerpool-shared-wallet vote-on-withdrawal u0 true)

;; 5. Execute approved withdrawal
(contract-call? .powerpool-shared-wallet execute-withdrawal u0)
