## Overview

This smart contract provides a decentralized infrastructure for managing government grant programs. It handles the entire lifecycle from fund allocation through disbursement tracking, ensuring every dollar is accounted for on an immutable public ledger.

## Core Functionality

### Grant Program Administration
- Create distinct grant programs with custom parameters
- Set eligibility criteria and maximum award amounts
- Define disbursement schedules and deadlines
- Track total program budgets and remaining funds

### Recipient Management
- Register eligible recipients with verification requirements
- Submit applications tied to specific grant programs
- Review and approve applications by authorized officials
- Handle rejection with documented reasoning

### Fund Disbursement
- Transfer approved amounts to verified recipients
- Record disbursement timestamps and transaction details
- Support partial payments and milestone-based releases
- Prevent duplicate payments and over-allocation

### Transparency & Auditing
- Public visibility into all grant programs
- Searchable history of applications and approvals
- Real-time tracking of fund utilization
- Immutable audit trail for compliance reviews

## Technical Architecture

### Data Structures
- **Programs**: Unique identifiers, budgets, status flags, metadata
- **Applications**: Recipient information, requested amounts, approval status
- **Disbursements**: Payment records with timestamps and references
- **Recipients**: Verified addresses with eligibility markers

### Security Model
- Contract owner with administrative privileges
- Role-based access for program managers
- Application authentication and authorization
- Reentrancy protection and balance verification

## Usage Scenarios

### Scenario 1: Emergency Relief Fund
A county creates an emergency relief program with $1M budget, allowing residents affected by natural disasters to apply for up to $5,000 per household.

### Scenario 2: Small Business Grant
A city launches a grant program supporting local businesses with $500K available, distributing funds based on employee count and revenue impact.

### Scenario 3: Education Stipend
A state education department manages scholarship distributions, tracking awards to students across multiple institutions with automated verification.

## Development

Built with Clarity smart contract language on the Stacks blockchain. Uses Clarinet for development, testing, and deployment workflows.

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity syntax
- Access to a Stacks wallet for deployment

### Testing
Run the complete test suite to verify all contract functions:
```bash
clarinet check
clarinet test
```

## Deployment

Deploy to devnet for testing, then proceed to testnet and mainnet after thorough validation of all functionality.

## License

Open source - intended for public benefit and government adoption.
