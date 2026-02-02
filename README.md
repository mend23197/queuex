## Overview

QueueX is a decentralized tokenized AI compute scheduler built on the Stacks blockchain using Clarity smart contracts. It enables efficient management and allocation of shared GPU resources through a queue-based system with tokenized access control.

## Features

### 🚀 **Core Functionality**
- **GPU Resource Registry**: Register and manage GPU compute resources
- **Tokenized Access Control**: Use compute tokens to access GPU resources
- **Priority Queue System**: Submit jobs with priority levels (1-10)
- **Automated Job Scheduling**: Smart assignment of jobs to available GPUs
- **Earnings Distribution**: GPU providers earn tokens from completed jobs
- **Job Management**: Submit, track, cancel, and complete compute jobs

### 🛡️ **Security & Governance**
- **Owner-based Control**: Contract initialization restricted to owner
- **Authorization Checks**: Users can only manage their own jobs and resources
- **Balance Verification**: Sufficient token balance required for job submission
- **Status Validation**: Prevents invalid state transitions

### 📊 **Analytics & Monitoring**
- **Queue Statistics**: Real-time metrics on jobs, tokens, and compute hours
- **User Job History**: Track individual user's job submissions
- **GPU Performance**: Monitor earnings and completion rates
- **Cost Estimation**: Calculate job costs before submission

## Smart Contract Architecture

### Constants
- `max-priority`: Maximum job priority level (10)
- `min-job-duration`: Minimum job duration (1 minute)
- `max-job-duration`: Maximum job duration (1440 minutes / 24 hours)
- `base-compute-cost`: Base cost per minute (100 tokens)
- `priority-multiplier`: Additional cost per priority level (50 tokens)

### Data Structures

#### GPU Registry
```clarity
{
  owner: principal,
  compute-power: uint,
  hourly-rate: uint,
  status: \"available\" | \"busy\" | \"maintenance\",
  total-jobs-completed: uint,
  reputation-score: uint
}
```

#### Job Queue
```clarity
{
  submitter: principal,
  gpu-id: (optional uint),
  job-type: string,
  priority: uint,
  duration: uint,
  cost: uint,
  status: \"queued\" | \"running\" | \"completed\" | \"failed\",
  created-at: uint,
  started-at: (optional uint),
  completed-at: (optional uint),
  result-hash: (optional string)
}
```

## Public Functions

### Initialization
- `initialize(initial-tokens)`: Initialize contract with token supply (owner only)

### GPU Management
- `register-gpu(compute-power, hourly-rate)`: Register a new GPU resource
- `withdraw-earnings(gpu-id)`: Withdraw accumulated earnings (GPU owner only)

### Token Management
- `purchase-tokens(amount)`: Purchase compute tokens

### Job Management
- `submit-job(job-type, priority, duration)`: Submit a compute job to the queue
- `assign-job(job-id, gpu-id)`: Assign a queued job to an available GPU
- `complete-job(job-id, result-hash)`: Mark job as completed (GPU owner only)
- `cancel-job(job-id)`: Cancel a queued job and receive refund

## Read-Only Functions

- `get-job-info(job-id)`: Retrieve job details
- `get-gpu-info(gpu-id)`: Retrieve GPU information
- `get-user-balance-read(user)`: Check user's token balance
- `get-user-job-history(user, start, limit)`: Get user's job history
- `get-queue-stats()`: Get overall queue statistics
- `get-job-cost-estimate(duration, priority)`: Estimate job cost
- `get-gpu-earnings(gpu-id)`: Check GPU accumulated earnings

## Usage Examples

### 1. Register a GPU
```clarity
(contract-call? .queuex-scheduler register-gpu u1000 u50)
;; Registers GPU with 1000 TFLOPS compute power at 50 tokens/hour
```

### 2. Purchase Compute Tokens
```clarity
(contract-call? .queuex-scheduler purchase-tokens u5000)
;; Purchases 5000 compute tokens
```

### 3. Submit a High-Priority Job
```clarity
(contract-call? .queuex-scheduler submit-job \"ml-training\" u8 u120)
;; Submits ML training job with priority 8 for 2 hours
```

### 4. Assign Job to GPU
```clarity
(contract-call? .queuex-scheduler assign-job u1 u1)
;; Assigns job #1 to GPU #1
```

### 5. Complete Job
```clarity
(contract-call? .queuex-scheduler complete-job u1 \"abcd1234hash\")
;; Marks job as completed with result hash
```

## Cost Calculation

Job cost is calculated using the formula:
```
Total Cost = (Duration × Base Cost) + (Priority × Priority Multiplier × Duration)
```

Example:
- 2-hour job (120 minutes) with priority 5
- Cost = (120 × 100) + (5 × 50 × 120) = 12,000 + 30,000 = 42,000 tokens

## Development Setup

### Prerequisites
- [Clarinet CLI](https://docs.hiro.so/clarinet)
- Node.js (for testing)

### Installation
1. Clone the repository
2. Navigate to project directory
3. Install dependencies:
   ```bash
   npm install
   ```

### Testing
```bash
# Run all tests
npm test

# Run tests with coverage
npm run test:report

# Watch mode
npm run test:watch
```

### Contract Validation
```bash
clarinet check
```

## Project Structure
```
queuex/
├── contracts/
│   └── queuex-scheduler.clar
├── tests/
│   └── queuex-scheduler.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Function restricted to contract owner |
| u101 | err-not-authorized | Caller not authorized for this operation |
| u102 | err-insufficient-tokens | Not enough tokens for operation |
| u103 | err-invalid-job-id | Job ID does not exist |
| u104 | err-job-already-exists | Job ID already exists |
| u105 | err-job-not-found | Job not found in queue |
| u106 | err-invalid-gpu-id | GPU ID does not exist |
| u107 | err-gpu-not-available | GPU is not available for assignment |
| u108 | err-invalid-priority | Priority level outside valid range |
| u109 | err-job-already-completed | Job is already completed |
| u110 | err-insufficient-balance | Insufficient token balance |
| u111 | err-invalid-duration | Job duration outside valid range |
| u112 | err-gpu-already-registered | GPU already registered |

## Future Enhancements

- **Cross-chain Integration**: Support for other blockchain networks
- **Advanced Scheduling**: ML-based job scheduling algorithms
- **Resource Optimization**: Dynamic pricing based on demand
- **Reputation System**: Enhanced GPU provider reputation tracking
- **Multi-GPU Jobs**: Support for jobs requiring multiple GPUs
- **Batch Processing**: Efficient handling of multiple small jobs

## License

This project is licensed under the ISC License.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## Support

For questions and support, please open an issue in the repository or contact the development team.