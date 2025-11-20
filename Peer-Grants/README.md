# Decentralized Research Funding Protocol Smart Contract

## Overview

A blockchain-based grant distribution system that enables transparent, peer-reviewed funding allocation for research projects. Researchers submit funding proposals that undergo evaluation by authorized reviewers, and approved proposals meeting quality thresholds receive automatic fund disbursement.

## Key Features

- Transparent proposal submission and tracking
- Peer-reviewed evaluation system with weighted scoring
- Automated fund disbursement for approved proposals
- Configurable review periods and approval thresholds
- Role-based access control for reviewers and administrators

## Technical Specifications

### Protocol Parameters

**Proposal Content Limits:**
- Maximum title length: 200 characters
- Maximum description length: 2,000 characters

**Financial Constraints:**
- Minimum funding request: 1,000,000 microSTX (1 STX)
- Maximum funding request: 100,000,000,000 microSTX (100,000 STX)
- Maximum treasury capacity: 1,000,000,000,000 microSTX (1,000,000 STX)

**Evaluation Requirements:**
- Review period: 144 blocks
- Minimum required reviews: 3
- Maximum score value: 100 points
- Approval threshold: 70 points (average)

### Scoring System

Reviews consist of four weighted components that combine to create a composite score:

- Technical Merit: 25% weight
- Innovation: 30% weight
- Feasibility: 25% weight
- Impact: 20% weight

## Core Functions

### For Researchers

**submit-funding-proposal**
```clarity
(submit-funding-proposal 
  (project-title (string-ascii 200))
  (project-description (string-ascii 2000))
  (requested-funding uint))
```
Submits a new research funding proposal for peer review. Returns the assigned proposal identifier.

### For Reviewers

**submit-review**
```clarity
(submit-review
  (proposal-identifier uint)
  (score-technical uint)
  (score-innovation uint)
  (score-feasibility uint)
  (score-impact uint))
```
Submits a detailed evaluation for a proposal during the review period. Each score must be between 0-100. Returns the calculated composite score.

### For Finalization

**finalize-proposal-review**
```clarity
(finalize-proposal-review (proposal-identifier uint))
```
Finalizes the evaluation after the review period ends and minimum reviews are met. Sets the proposal status to "approved" or "rejected" based on the average score.

**disburse-approved-funding**
```clarity
(disburse-approved-funding (proposal-identifier uint))
```
Transfers funds to the principal investigator of an approved proposal. Can only be called once per proposal.

### For Administration

**add-authorized-reviewer**
```clarity
(add-authorized-reviewer (reviewer-address principal))
```
Grants evaluation privileges to a qualified peer reviewer. Only callable by the admin.

**remove-authorized-reviewer**
```clarity
(remove-authorized-reviewer (reviewer-address principal))
```
Revokes evaluation privileges from a reviewer. Only callable by the admin.

**fund-treasury**
```clarity
(fund-treasury (deposit-amount uint))
```
Adds funds to the contract treasury for future grant distributions. Anyone can contribute.

## Read-Only Functions

**fetch-proposal-data**
```clarity
(fetch-proposal-data (proposal-identifier uint))
```
Retrieves complete proposal information including evaluation metrics.

**fetch-reviewer-assessment**
```clarity
(fetch-reviewer-assessment (proposal-identifier uint) (reviewer-address principal))
```
Retrieves a specific reviewer's evaluation for a proposal.

**is-authorized-reviewer**
```clarity
(is-authorized-reviewer (reviewer-address principal))
```
Checks if an address has active reviewer authorization.

**fetch-protocol-metrics**
```clarity
(fetch-protocol-metrics)
```
Returns current protocol statistics including proposal count and treasury balance.

**fetch-disbursement-details**
```clarity
(fetch-disbursement-details (proposal-identifier uint))
```
Retrieves disbursement record for a funded proposal.

**is-review-period-complete**
```clarity
(is-review-period-complete (block-submitted uint))
```
Determines if the review period has expired for a proposal.

## Proposal Lifecycle

1. **Submission**: Researcher submits proposal with title, description, and funding amount
2. **Review Period**: Authorized reviewers evaluate the proposal (144 blocks)
3. **Evaluation**: Minimum 3 reviews required with scores in four categories
4. **Finalization**: After review period, proposal is approved or rejected based on average score
5. **Disbursement**: Approved proposals receive automatic fund transfer

## Status Values

- **pending**: Under review, awaiting evaluations
- **approved**: Met approval threshold, eligible for funding
- **rejected**: Did not meet approval threshold
- **funded**: Funds successfully disbursed to researcher

## Error Codes

### Access Control
- `u100`: Unauthorized access
- `u111`: Not an authorized evaluator
- `u117`: Invalid evaluator address

### Proposal Issues
- `u101`: Proposal not found
- `u105`: Proposal already exists
- `u106`: Proposal already evaluated
- `u112`: Proposal already funded
- `u113`: Proposal not approved

### Validation Errors
- `u102`: Invalid proposal title
- `u103`: Invalid proposal description
- `u104`: Invalid funding amount
- `u110`: Invalid score

### Review Process
- `u107`: Evaluation period not ended
- `u114`: Evaluation period still active
- `u109`: Evaluator already voted
- `u115`: Insufficient evaluations

### Financial Operations
- `u108`: Insufficient contract balance
- `u118`: Contract balance overflow
- `u116`: Transfer failed

## Security Considerations

- Only authorized reviewers can submit evaluations
- Reviewers cannot evaluate the same proposal twice
- Reviews must be submitted during the active review period
- Funds can only be disbursed once per approved proposal
- Treasury deposits are validated to prevent overflow
- Admin functions are restricted to the contract deployer

## Usage Example

### Submitting a Proposal
```clarity
(contract-call? .research-funding submit-funding-proposal
  "Novel Quantum Computing Algorithm"
  "This research proposes a breakthrough algorithm for quantum error correction..."
  u50000000) ;; 50 STX
```

### Reviewing a Proposal
```clarity
(contract-call? .research-funding submit-review
  u1 ;; proposal-identifier
  u85 ;; technical score
  u90 ;; innovation score
  u75 ;; feasibility score
  u80) ;; impact score
```

### Finalizing and Funding
```clarity
;; After review period ends
(contract-call? .research-funding finalize-proposal-review u1)

;; If approved
(contract-call? .research-funding disburse-approved-funding u1)
```