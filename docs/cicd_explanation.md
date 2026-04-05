# CI/CD Pipeline — Documentation
## Task 6 — GitHub Actions

---

## Pipeline Overview

File: `.github/workflows/test.yml`

The pipeline has two **parallel jobs** that run on every push/PR to `main`:

---

## Job 1: `test`

### Stage 1 — Checkout
Uses `actions/checkout@v4` with `submodules: recursive` to also pull `lib/forge-std` (git submodule).

### Stage 2 — Install Foundry
Uses the official `foundry-rs/foundry-toolchain@v1` action to install `forge`, `cast`, and `anvil` on the runner.

### Stage 3 — Compile
```
forge build --sizes
```
Compiles all contracts and prints their bytecode sizes. Fails fast if any contract has a compilation error.

### Stage 4 — Unit + Fuzz Tests
```
forge test --no-match-contract ForkTests -vvv
```
Runs all tests except fork tests (which require an RPC key). Includes unit, fuzz, and invariant tests. `-vvv` shows full traces on failure.

### Stage 5 — Invariant Tests (explicit)
```
forge test --match-test invariant_ -vvv
```
Explicitly targets invariant test functions to ensure they're not accidentally skipped.

### Stage 6 — Fork Tests
```
forge test --match-contract ForkTests --fork-url $ETH_RPC_URL -vvv
```
Runs fork tests using `ETH_RPC_URL` from GitHub repository secrets. `continue-on-error: true` prevents pipeline failure if the secret isn't configured.

### Stage 7 — Gas Report
```
forge test --gas-report
```
Outputs a table of gas usage per function call. Saved as artifact `gas-report.txt` for review in the Actions UI.

### Stage 8 — Coverage
```
forge coverage --report lcov
```
Generates `lcov.info` coverage file, uploaded as artifact. Can be integrated with Codecov for PR coverage comments.

---

## Job 2: `slither`

Runs **Slither** static analysis after tests pass.

Uses `crytic/slither-action@v0.4.0` targeting the `src/` directory. `--exclude-dependencies` prevents false positives from `forge-std`. `fail-on: high` — pipeline fails only on high-severity findings. Results are exported as SARIF and uploaded to GitHub's Security tab via `codeql-action/upload-sarif`.

---

## How to Add RPC Secret

1. Go to GitHub repo → Settings → Secrets and Variables → Actions
2. Add `ETH_RPC_URL` = `https://eth-mainnet.g.alchemy.com/v2/YOUR_API_KEY`
