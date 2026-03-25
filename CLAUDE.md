# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Blockchain-based IP tokenization launchpad MVP on Ethereum. A closed-loop fundraising platform where companies create IP-backed token presale campaigns, admins approve them, and investors commit funds. Campaigns have binary outcomes: success (tokens minted and distributed) or failure (full refund). Phase 1 intentionally excludes secondary trading, DEX, governance, KYC, and token transfers.

## Tech Stack

- **Monorepo**: pnpm workspaces + Turborepo
- **Smart Contracts**: Solidity (Foundry), OpenZeppelin v5
- **Frontend**: Next.js 15 (App Router), Tailwind CSS, shadcn/ui
- **Web3**: wagmi v2 + viem + ConnectKit
- **Backend**: Hono + Prisma + PostgreSQL
- **Shared**: Types, ABIs, and constants in `packages/shared`

## Build & Dev Commands

```bash
pnpm install                    # Install all dependencies
turbo dev                       # Run all packages in parallel (web, api, anvil)
turbo build                     # Build all packages
turbo test                      # Run all tests
turbo lint                      # Lint all packages
```

### Contracts (packages/contracts)
```bash
forge build                     # Compile contracts
forge test -vvv                 # Run all tests with verbose output
forge test --match-test testFunctionName  # Run a single test
forge test --match-contract CampaignTest  # Run tests in one file
forge coverage                  # Coverage report
forge snapshot                  # Gas snapshots
forge fmt                       # Format Solidity
forge script script/Deploy.s.sol --broadcast --rpc-url http://localhost:8545  # Deploy locally
```

### Frontend (packages/web)
```bash
pnpm --filter web dev           # Next.js dev server
pnpm --filter web build         # Production build
pnpm --filter web lint          # Lint
wagmi generate                  # Regenerate type-safe contract hooks from ABIs
```

### Backend (packages/api)
```bash
pnpm --filter api dev           # Dev server with watch
pnpm --filter api test          # Run tests
npx prisma migrate dev          # Run migrations
npx prisma generate             # Regenerate Prisma client
```

## Architecture

### Smart Contracts (Factory Pattern)
- **CampaignFactory.sol** — Singleton registry. Deploys Campaign instances. Holds admin roles (AccessControl) and global emergency pause (Pausable).
- **Campaign.sol** — One per campaign. All fund logic: commit, finalize, pro-rata allocation, claim tokens, claim refund, company withdraw. Status is computed from timestamps + flags via `getStatus()`, not stored as explicit state transitions.
- **IPToken.sol** — ERC20 minted by Campaign on successful finalization. Immutable supply.

### Pro-rata Allocation Formula
```
accepted_contribution = (investor_commitment * maxRaise) / totalCommitted
token_allocation = accepted_contribution / tokenPrice
refund = investor_commitment - accepted_contribution
```

### Campaign Lifecycle
`Created → Approved → Live → Ended → Finalized (Success | Fail)`

Live/Ended transitions are time-based (computed from `block.timestamp`), not explicit state changes.

### Role Gating
No traditional auth — wallet address determines role:
- **Admin**: checked via `factory.hasRole(CAMPAIGN_ADMIN_ROLE, address)` on-chain
- **Company**: the wallet that created the campaign
- **Investor**: any connected wallet

### Backend Purpose
Read-optimization layer only. All financial truth lives on-chain. The indexer listens for contract events and writes to PostgreSQL for fast frontend queries. On startup, it backfills from the factory's deployment block.

### ABI Flow
Foundry compiles → ABIs copied to `packages/shared/src/abis/` → wagmi CLI generates type-safe React hooks in `packages/web/src/generated/`.

## Key Design Constraints

- Funds locked in contract until finalization — non-custodial at contract level
- Token minting only on successful finalization
- Binary campaign outcomes only (no partial success)
- `acceptedAsset`: `address(0)` = ETH, otherwise ERC20 address (stablecoin support)
- ReentrancyGuard on all fund-moving functions
- Factory-level pause propagates to all campaigns
