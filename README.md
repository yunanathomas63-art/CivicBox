
## Overview

CivicBox creates a tamper-proof record of public complaints and responses, ensuring transparency and accountability in public service management. The system supports categorized complaints, priority levels, voting mechanisms, and authorized response management.

## Features

### Core Functionality
- **Submit Complaints**: Citizens can submit detailed complaints with categories and priorities
- **Response Management**: Authorized responders can reply to and update complaint status
- **Voting System**: Public voting on complaints to gauge community support
- **Status Tracking**: Real-time status updates from submission to resolution
- **Category Analytics**: Statistical tracking across different complaint categories

### Administrative Controls
- **Authorized Responders**: Admin-controlled authorization system for official responders
- **Contract Pause**: Emergency pause functionality for maintenance
- **Assignment System**: Complaints can be assigned to specific responders

### Data Integrity
- **Immutable Records**: All complaints and responses are permanently recorded
- **Transparent History**: Complete audit trail of all complaint interactions
- **Decentralized Storage**: No single point of failure or control

## Contract Structure

### Constants
- **Status Levels**: Open, In Progress, Resolved, Closed
- **Priority Levels**: Low, Medium, High, Critical
- **Categories**: Infrastructure, Public Services, Safety, Environment, Governance, Other

### Key Data Maps
- `complaints`: Core complaint data with metadata
- `complaint-responses`: Threaded responses to complaints
- `complaint-votes`: Community voting records
- `authorized-responders`: Admin-controlled responder permissions
- `category-stats`: Statistical tracking per category

## Usage

### For Citizens

#### Submit a Complaint
```clarity
(contract-call? .complaint-portal submit-complaint
  "Broken streetlight on Main St"
  "The streetlight at Main St and 1st Ave has been broken for 2 weeks, creating safety issues for pedestrians at night."
  u1  ;; CATEGORY-INFRASTRUCTURE
  u3  ;; PRIORITY-HIGH
  (some "Main St & 1st Ave")
  true)  ;; public-visible
```

#### Vote on a Complaint
```clarity
(contract-call? .complaint-portal vote-complaint u1 true)  ;; upvote complaint #1
```

#### Check Your Complaints
```clarity
(contract-call? .complaint-portal get-user-complaints tx-sender)
```

### For Authorized Responders

#### Respond to a Complaint
```clarity
(contract-call? .complaint-portal add-response 
  u1 
  "We have received your complaint and will investigate within 48 hours.")
```

#### Update Status
```clarity
(contract-call? .complaint-portal update-complaint-status u1 u2)  ;; Set to IN-PROGRESS
```

#### Assign Complaint
```clarity
(contract-call? .complaint-portal assign-complaint u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### For Administrators

#### Authorize a Responder
```clarity
(contract-call? .complaint-portal authorize-responder 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Read-Only Functions

### Query Complaints
- `get-complaint(complaint-id)`: Get full complaint details
- `get-response(complaint-id, response-id)`: Get specific response
- `get-user-complaints(principal)`: List user's complaints
- `get-vote-counts(complaint-id)`: Get vote statistics

### System Analytics
- `get-contract-stats()`: Overall system statistics
- `get-category-stats(category)`: Category-specific metrics
- `get-complaint-counter()`: Total complaints submitted

## Categories

1. **Infrastructure** (u1): Roads, utilities, public buildings
2. **Public Services** (u2): Transportation, waste management, permits
3. **Safety** (u3): Police, fire, emergency services
4. **Environment** (u4): Pollution, parks, environmental health
5. **Governance** (u5): Government processes, transparency issues
6. **Other** (u6): Miscellaneous complaints

## Priority Levels

1. **Low** (u1): Non-urgent issues that can wait
2. **Medium** (u2): Standard issues requiring attention
3. **High** (u3): Urgent issues needing prompt response
4. **Critical** (u4): Emergency situations requiring immediate action

## Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Setup
```bash
# Clone and navigate to project
git clone <repository-url>
cd CivicBox

# Install dependencies
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Testing
The project includes comprehensive TypeScript tests covering all major functionality:
- Complaint submission and validation
- Response management
- Voting mechanisms
- Administrative functions
- Error handling

## Security Considerations

- **Input Validation**: All user inputs are validated for type and constraints
- **Authorization Checks**: Admin functions are properly protected
- **Error Handling**: Comprehensive error codes prevent undefined behavior
- **Immutability**: Critical data cannot be modified once written

## Error Codes

- `u401`: Unauthorized access
- `u404`: Complaint not found
- `u400`: Invalid status
- `u409`: Already exists
- `u422`: Invalid category
- `u406`: Empty description
- `u407`: Invalid priority
- `u410`: Complaint already closed

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For technical support or questions about CivicBox, please:
- Open an issue in the GitHub repository
- Review the contract documentation
- Check existing test cases for usage examples

---

Built with ❤️ for transparent governance and civic engagement.