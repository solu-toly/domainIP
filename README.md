# domainIP

A decentralized domain name trademark registration system built on the Stacks blockchain that secures brand identity against synthetic squatting through on-chain intellectual property registration and community-driven conflict resolution.

## Overview

domainIP provides a trustless solution for registering domain names as on-chain intellectual property, enabling transparent ownership tracking and decentralized dispute resolution. The system prevents domain squatting while maintaining a complete audit trail of ownership changes through blockchain-based records.

## Features

- **On-Chain Domain Registration**: Register domain names as intellectual property with trademark information and metadata
- **Decentralized Dispute Resolution**: Community-driven voting mechanism for resolving ownership conflicts
- **Transparent Ownership History**: Complete audit trail of all domain transfers and ownership changes
- **Anti-Squatting Protection**: Economic disincentives through registration fees and dispute stakes
- **Voter Reputation System**: Track and reward accurate dispute resolution participation
- **Metadata Management**: Attach and update external metadata URLs for domain documentation
- **Transfer Management**: Secure ownership transfers with recorded reasons
- **Domain Renunciation**: Release domains back to public availability

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity 3.0
- **Contract Version**: 1.0.0

### Contract Constants

| Constant | Value | Description |
|----------|-------|-------------|
| MIN-DOMAIN-LENGTH | 3 | Minimum characters for domain names |
| MAX-DOMAIN-LENGTH | 64 | Maximum characters for domain names |
| REGISTRATION-FEE | 1,000,000 microSTX | 1 STX registration cost |
| DISPUTE-STAKE | 5,000,000 microSTX | 5 STX required to file dispute |
| DISPUTE-DURATION | 144 blocks | ~24 hours voting period |
| VOTING-QUORUM | 3 votes | Minimum votes for resolution |

### Data Structures

**Domain Registration**
- Owner principal
- Registration block height
- Trademark information (up to 256 characters)
- Optional metadata URL (up to 256 characters)
- Active status flag
- Dispute count

**Dispute Records**
- Domain name reference
- Challenger and current owner principals
- Dispute reason (up to 512 characters)
- Creation timestamp
- Resolution status and outcome
- Vote tallies for both parties
- Staked amount

**Voter Reputation**
- Total votes cast
- Successful votes count
- Calculated reputation score (0-100)

## Installation

### Prerequisites

- [Node.js](https://nodejs.org/) v18 or higher
- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Stacks CLI](https://docs.stacks.co/docs/command-line-interface) (optional)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd domainIP
```

2. Install dependencies:
```bash
cd domainIP_contract
npm install
```

3. Verify contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

## Usage Examples

### Registering a Domain

Register a domain name with trademark information:

```clarity
(contract-call? .domainIP register-domain
  "mybrand"
  "MyBrand Inc. - Registered Trademark #12345678"
  (some "https://mybrand.com/trademark-info.json"))
```

**Parameters:**
- `domain-name`: ASCII string (3-64 characters)
- `trademark-info`: Trademark details (up to 256 characters)
- `metadata-url`: Optional URL to additional information

**Cost:** 1 STX (1,000,000 microSTX)

### Checking Domain Availability

```clarity
(contract-call? .domainIP is-domain-registered "mybrand")
```

Returns `true` if registered, `false` if available.

### Retrieving Domain Information

```clarity
(contract-call? .domainIP get-domain-info "mybrand")
```

Returns domain data including owner, registration block, trademark info, and status.

### Transferring Domain Ownership

```clarity
(contract-call? .domainIP transfer-domain
  "mybrand"
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  "Sold to new owner per purchase agreement")
```

Only the current owner can transfer. Domain must not have active disputes.

### Updating Domain Metadata

```clarity
(contract-call? .domainIP update-domain-metadata
  "mybrand"
  (some "https://mybrand.com/updated-info.json"))
```

### Filing a Dispute

Challenge a domain registration:

```clarity
(contract-call? .domainIP file-dispute
  "mybrand"
  "This domain infringes on our registered trademark. Evidence: [detailed explanation]")
```

**Requirements:**
- Cannot be the current owner
- Must stake 5 STX (returned if dispute succeeds)
- Domain becomes inactive during dispute period

**Returns:** Dispute ID for tracking

### Voting on Disputes

Community members vote on disputes:

```clarity
(contract-call? .domainIP vote-on-dispute
  u0  ;; dispute-id
  true)  ;; true = vote for challenger, false = vote for owner
```

**Rules:**
- Each voter can vote once per dispute
- Votes must be cast within 144 blocks (~24 hours)
- Builds reputation score for accurate voting

### Resolving Disputes

After voting period or quorum reached:

```clarity
(contract-call? .domainIP resolve-dispute u0)
```

**Resolution Logic:**
- Challenger wins if more votes in their favor
- Winner receives staked amount back
- Domain transfers to challenger if they win
- Domain reactivates for owner if they win
- Voter reputations updated based on majority outcome

### Renouncing a Domain

Release domain back to availability:

```clarity
(contract-call? .domainIP renounce-domain "mybrand")
```

Only the owner can renounce. Domain becomes available for re-registration.

### Checking Voter Reputation

```clarity
(contract-call? .domainIP get-voter-reputation 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Returns total votes, successful votes, and reputation score (0-100).

### Viewing Domain History

Track ownership changes over time:

```clarity
(contract-call? .domainIP get-domain-history "mybrand" u0)
```

Returns historical record including previous owner, new owner, transfer timestamp, and reason.

## Contract Functions Documentation

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `is-domain-registered` | domain-name | bool | Check if domain exists |
| `get-domain-info` | domain-name | domain-data or none | Retrieve full domain record |
| `get-domain-owner` | domain-name | principal or none | Get current owner |
| `get-dispute-info` | dispute-id | dispute-data or none | Retrieve dispute details |
| `get-vote-info` | dispute-id, voter | vote-data or none | Check how voter voted |
| `get-voter-reputation` | voter | reputation-data | Get voter statistics |
| `get-domain-count` | - | uint | Total registered domains |
| `get-dispute-count` | - | uint | Total disputes filed |
| `get-domain-history` | domain-name, version | history-data or none | Get ownership history entry |

### Public Functions

| Function | Parameters | Fee/Stake | Description |
|----------|------------|-----------|-------------|
| `register-domain` | domain-name, trademark-info, metadata-url | 1 STX | Register new domain |
| `transfer-domain` | domain-name, new-owner, reason | - | Transfer ownership |
| `update-domain-metadata` | domain-name, new-metadata-url | - | Update metadata URL |
| `file-dispute` | domain-name, reason | 5 STX | Challenge ownership |
| `vote-on-dispute` | dispute-id, vote-for-challenger | - | Cast vote on dispute |
| `resolve-dispute` | dispute-id | - | Finalize dispute outcome |
| `renounce-domain` | domain-name | - | Release domain |

### Error Codes

| Code | Constant | Meaning |
|------|----------|---------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission |
| u101 | ERR-DOMAIN-ALREADY-REGISTERED | Domain name taken |
| u102 | ERR-DOMAIN-NOT-FOUND | Domain doesn't exist |
| u103 | ERR-INVALID-DOMAIN-NAME | Invalid length or format |
| u104 | ERR-DISPUTE-ALREADY-EXISTS | Active dispute present |
| u105 | ERR-DISPUTE-NOT-FOUND | Dispute ID invalid |
| u106 | ERR-INVALID-VOTE | Voting requirements not met |
| u107 | ERR-DISPUTE-ALREADY-RESOLVED | Dispute finalized |
| u108 | ERR-INSUFFICIENT-STAKE | Insufficient funds |
| u109 | ERR-TRANSFER-FAILED | STX transfer error |
| u110 | ERR-DISPUTE-PERIOD-ACTIVE | Cannot transfer during dispute |
| u111 | ERR-ALREADY-VOTED | Voter already participated |

## Deployment Guide

### Local Development Network

1. Start Clarinet console:
```bash
cd domainIP_contract
clarinet console
```

2. Deploy and test in REPL:
```clarity
::deploy .domainIP
(contract-call? .domainIP register-domain "test" "Test Brand" none)
```

### Testnet Deployment

1. Configure Stacks testnet account in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployment generate --testnet
clarinet deployment apply -p deployments/testnet.yaml
```

3. Verify deployment:
```bash
clarinet deployment status --testnet
```

### Mainnet Deployment

1. Audit contract thoroughly (recommended: professional audit)

2. Configure mainnet deployment:
```bash
clarinet deployment generate --mainnet
```

3. Review deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployment apply -p deployments/mainnet.yaml
```

5. Verify contract on Stacks explorer

## Testing

The project includes comprehensive test coverage using Vitest and Clarinet SDK.

### Run All Tests
```bash
npm test
```

### Run Tests with Coverage
```bash
npm run test:report
```

### Watch Mode
```bash
npm run test:watch
```

### Test Coverage Areas
- Domain registration with valid/invalid names
- Duplicate registration prevention
- Ownership transfers and authorization
- Dispute filing and voting mechanics
- Quorum and voting period enforcement
- Stake handling and refunds
- Reputation score calculations
- Domain history tracking
- Metadata updates

## Security Considerations

### Economic Security
- **Registration Fee**: 1 STX fee prevents spam registrations
- **Dispute Stake**: 5 STX stake ensures serious challenges only
- **Stake Return**: Winners recover stake, discouraging frivolous disputes

### Access Control
- Only domain owners can transfer or update metadata
- Owners cannot dispute their own domains
- Single vote per address per dispute prevents vote manipulation
- Contract owner receives registration fees (consider DAO governance)

### Operational Security
- Domains locked during active disputes prevent ownership manipulation
- Voting deadline enforced via block height comparison
- Complete ownership history provides transparency and auditability
- Domain validation prevents invalid name formats

### Known Limitations
- Voting quorum of 3 is relatively low (adjust for production based on expected participation)
- No slashing mechanism for malicious voters (reputation system only)
- Contract owner is fixed at deployment (consider decentralized governance)
- No fee adjustment mechanism (fees are hardcoded constants)
- Dispute stake returned in full (consider partial burn for losing party)

### Best Practices
1. Always verify domain availability before registration
2. Include detailed trademark information for dispute defense
3. Store comprehensive metadata off-chain (use IPFS or similar)
4. Participate in dispute voting to build reputation
5. Monitor registered domains for unauthorized disputes
6. Keep metadata URLs accessible and up-to-date
7. Document transfer reasons clearly for audit trail

### Recommendations for Production
- Conduct professional smart contract audit
- Implement multi-sig for contract owner functions
- Consider graduated fee structure based on domain length
- Add domain renewal mechanism for long-term registrations
- Implement delegated voting for larger community participation
- Add emergency pause functionality for critical vulnerabilities
- Consider integration with existing DNS systems for verification

## License

This project is provided as-is for educational and commercial use. Please review and audit thoroughly before production deployment.

## Contributing

Contributions are welcome. Please ensure:
- All tests pass before submitting pull requests
- New features include comprehensive test coverage
- Code follows Clarity best practices
- Documentation is updated for any interface changes

## Support

For issues, questions, or contributions, please open an issue in the project repository.

## Version History

- **v1.0.0**: Initial release with core domain registration and dispute resolution functionality
