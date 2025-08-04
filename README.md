# 🎨 Creative Grant DAO

A decentralized autonomous organization for funding creative projects through milestone-based smart contracts on the Stacks blockchain.

## 🌟 Overview

Creative Grant DAO enables artists to pitch their creative projects, receive community funding, and deliver work through structured milestones. The platform ensures accountability through smart contract automation and community governance.

## ✨ Features

- 👤 **Artist Registration**: Artists can create profiles with portfolios
- 📝 **Proposal Submission**: Submit detailed project proposals with milestone breakdowns
- 🗳️ **Community Voting**: Decentralized voting on funding proposals
- 💰 **Milestone-Based Funding**: Funds released upon milestone completion
- 🔍 **Transparent Tracking**: All activities recorded on-chain

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
git clone <repository-url>
cd creative-grant-dao
clarinet check
```

## 📖 Usage Guide

### For Artists

#### 1️⃣ Register Your Profile
```clarity
(contract-call? .creative-grant-dao register-artist 
  "Artist Name" 
  "Brief bio describing your work" 
  "portfolio-hash-from-ipfs")
```

#### 2️⃣ Submit a Proposal
```clarity
(contract-call? .creative-grant-dao submit-proposal
  "Project Title"
  "Detailed project description"
  u1000000  ;; funding amount in microSTX
  (list "Milestone 1 desc" "Milestone 2 desc" "Milestone 3 desc" "" "")
  (list u30 u40 u30 u0 u0))  ;; percentage breakdown
```

#### 3️⃣ Submit Milestone Deliverables
```clarity
(contract-call? .creative-grant-dao submit-milestone-deliverable
  u1  ;; milestone-id
  "deliverable-hash-from-ipfs")
```

### For Community Members

#### 🗳️ Vote on Proposals
```clarity
(contract-call? .creative-grant-dao vote-on-proposal
  u1    ;; proposal-id
  true) ;; true for yes, false for no
```

#### 💸 Fund Approved Proposals
```clarity
(contract-call? .creative-grant-dao fund-proposal u1)
```

### For DAO Administrators

#### ✅ Approve Completed Milestones
```clarity
(contract-call? .creative-grant-dao approve-milestone u1)
```

#### ⚙️ Update DAO Settings
```clarity
(contract-call? .creative-grant-dao set-voting-period u2880)  ;; blocks
(contract-call? .creative-grant-dao set-min-votes-required u5)
```

## 🔍 Query Functions

### Get Proposal Details
```clarity
(contract-call? .creative-grant-dao get-proposal u1)
```

### Get Artist Profile
```clarity
(contract-call? .creative-grant-dao get-artist-profile 'SP1234...)
```

### Get Milestone Status
```clarity
(contract-call? .creative-grant-dao get-milestone u1)
```

## 🏗️ Contract Architecture

### Data Structures

- **Proposals**: Store project details, voting results, and status
- **Milestones**: Track deliverables and funding percentages
- **Artist Profiles**: Maintain creator information and history
- **Votes**: Record community decisions
