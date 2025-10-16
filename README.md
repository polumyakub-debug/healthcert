
A decentralized credential registry system for health workers built on Stacks blockchain using Clarity smart contracts.

## Overview

HealthCert is a comprehensive credential management system that allows health workers to register their professional credentials on the blockchain, ensuring transparency, immutability, and easy verification of qualifications. The system supports multiple certification authorities and provides a robust framework for credential validation.

## Architecture

The HealthCert system consists of two main smart contracts:

### 1. Health Credential Registry (`health-credential-registry.clar`)
- **Primary Contract**: Manages health worker credentials and profiles
- **Core Features**:
  - Health worker registration and profile management
  - Credential issuance and verification
  - Credential status tracking (active, suspended, revoked)
  - License renewal and expiration management
  - Secure credential lookup and validation

### 2. Certification Authority (`certification-authority.clar`)
- **Secondary Contract**: Manages certification authorities and their permissions
- **Core Features**:
  - Authority registration and verification
  - Permission management for credential issuance
  - Authority status tracking
  - Authorized issuer management

## Key Features

### 🔐 Secure Registration
- Health workers can register with comprehensive profile information
- Unique credential IDs prevent duplicate registrations
- Cryptographic verification of credentials

### 📋 Credential Management
- Issue credentials with specific specializations
- Track credential status and validity periods
- Support for multiple credential types per worker
- Automatic expiration handling

### ✅ Verification System
- Real-time credential verification
- Authority validation for issuers
- Public credential lookup functionality
- Status checking (active/suspended/revoked)

### 🏛️ Authority Management
- Certified authority registration
- Permission-based credential issuance
- Authority status monitoring
- Decentralized governance support

## Data Structures

### Health Worker Profile
```clarity
{
  name: (string-ascii 100),
  specialty: (string-ascii 50),
  license-number: (string-ascii 50),
  issued-at: uint,
  expires-at: uint,
  status: (string-ascii 20),
  issuing-authority: principal
}
```

### Certification Authority
```clarity
{
  name: (string-ascii 100),
  country: (string-ascii 50),
  authorized: bool,
  registered-at: uint,
  credentials-issued: uint
}
```

## Smart Contract Functions

### Health Credential Registry

#### Public Functions
- `register-health-worker`: Register a new health worker
- `issue-credential`: Issue a credential to a health worker
- `verify-credential`: Verify a worker's credential status
- `update-credential-status`: Update credential status
- `renew-credential`: Renew an expiring credential
- `get-worker-credentials`: Retrieve all credentials for a worker

#### Read-Only Functions
- `get-credential`: Get credential details by ID
- `is-credential-valid`: Check if credential is currently valid
- `get-worker-profile`: Get health worker profile information
- `count-active-credentials`: Count active credentials in system

### Certification Authority

#### Public Functions
- `register-authority`: Register a new certification authority
- `authorize-authority`: Authorize an authority to issue credentials
- `revoke-authority`: Revoke authority permissions
- `update-authority-info`: Update authority information

#### Read-Only Functions
- `get-authority-info`: Get authority details
- `is-authorized-authority`: Check if authority is authorized
- `get-authority-stats`: Get authority statistics

## Error Codes

| Code | Description |
|------|-------------|
| u100 | Worker already registered |
| u101 | Credential already exists |
| u102 | Unauthorized issuer |
| u103 | Invalid credential ID |
| u104 | Credential not found |
| u105 | Authority not found |
| u106 | Authority not authorized |
| u107 | Invalid expiration date |
| u108 | Credential expired |
| u109 | Invalid status transition |

## Usage Examples

### Register a Health Worker
```clarity
(register-health-worker 
  "Dr. Sarah Johnson" 
  "Cardiology" 
  "MD-12345-2024")
```

### Issue a Credential
```clarity
(issue-credential 
  'SP1234...HEALTH-WORKER
  "Advanced Cardiac Surgery"
  u8760) ;; Valid for 1 year (8760 blocks)
```

### Verify a Credential
```clarity
(verify-credential 'SP1234...HEALTH-WORKER)
```

## Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js (for testing)

### Setup
1. Clone the repository
2. Navigate to project directory: `cd healthcert`
3. Check contracts: `clarinet check`
4. Run tests: `clarinet test`

### Testing
The project includes comprehensive tests for all contract functions:
- Unit tests for individual functions
- Integration tests for cross-contract interactions
- Edge case testing for error conditions

## Security Considerations

- **Access Control**: Only authorized authorities can issue credentials
- **Data Integrity**: All credential data is immutable once issued
- **Privacy**: Personal information is stored securely on-chain
- **Verification**: Public verification without exposing sensitive data

## Roadmap

- [ ] Multi-signature support for authority operations
- [ ] Credential delegation and proxy management
- [ ] Integration with external identity providers
- [ ] Mobile app for credential verification
- [ ] Batch operations for large-scale deployments

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions, issues, or contributions, please open an issue on GitHub or contact the development team.

---

**HealthCert** - Securing health credentials on the blockchain 🔒