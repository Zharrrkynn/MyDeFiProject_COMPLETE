# MyDeFiProject — Assignment 2: DeFi Protocol Development

Foundry-based project implementing an AMM (DEX) and Lending Pool from scratch.

## Structure

```
src/
  ERC20Token.sol     — Custom ERC-20 token
  LPToken.sol        — LP token (extends ERC20Token)
  AMM.sol            — Constant product AMM with 0.3% fee
  LendingPool.sol    — Lending/borrowing with 75% LTV

test/
  ERC20Token.t.sol   — 12 unit + 2 fuzz + 2 invariant tests
  AMM.t.sol          — 16 unit + 2 fuzz tests
  LendingPool.t.sol  — 14 unit tests (interest accrual, liquidation)
  ForkTests.t.sol    — 4 mainnet fork tests

docs/
  amm_analysis.md          — Task 4: AMM math analysis (3 pages)
  testing_explanation.md   — Task 1: Fuzz vs unit testing
  fork_testing_explanation.md — Task 2: Fork testing explanation
  cicd_explanation.md      — Task 6: Pipeline documentation

.github/workflows/test.yml — CI/CD pipeline
```

## Quick Start

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash && foundryup

# Run all tests (no fork)
forge test -vvv

# Gas report
forge test --gas-report

# Coverage
forge coverage

# Fork tests (requires Alchemy/Infura key)
export ETH_RPC_URL="https://eth-mainnet.g.alchemy.com/v2/YOUR_KEY"
forge test --match-contract ForkTests --fork-url $ETH_RPC_URL -vvv

# Slither static analysis
pip install slither-analyzer
slither src/ --exclude-dependencies
```
