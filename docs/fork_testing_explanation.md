# Fork Testing — Benefits and Limitations
## Task 2 — Explanation

---

## What is Fork Testing?

Fork testing uses Foundry's `vm.createSelectFork(rpcUrl)` to create a local copy of a live blockchain at a specific block. Tests then run against real deployed contracts (Uniswap, USDC, Aave, etc.) without spending real ETH or needing deployments.

---

## `vm.createSelectFork` and `vm.rollFork`

**`vm.createSelectFork(url)`** — creates a fork at the latest block (or at a specific block if `vm.createSelectFork(url, blockNumber)` is used) and immediately activates it. All subsequent EVM calls go to this fork.

**`vm.rollFork(blockNumber)`** — after a fork is active, this rolls the fork's state to a different block number. Useful for testing protocol behavior at a specific historical moment, or for comparing state before/after a known event (e.g., after a governance proposal).

```solidity
function setUp() public {
    vm.createSelectFork(vm.envString("ETH_RPC_URL")); // latest block
}

function test_HistoricalState() public {
    vm.rollFork(18_000_000); // roll back to Sep 2023
    // Now block.number == 18_000_000 and all state matches that block
}
```

---

## Benefits

1. **Test against real contracts** — no need to mock Uniswap, USDC, Chainlink, etc. You use the actual deployed bytecode and state.
2. **Reproducible** — pinning to a block number gives deterministic results regardless of when the test runs.
3. **No deployment cost** — simulate complex multi-protocol interactions locally for free.
4. **Integration testing** — discover issues with how your contract interacts with real DeFi protocols before mainnet deployment.
5. **Historical replay** — reproduce past exploits or verify behavior at any block.

## Limitations

1. **Requires RPC access** — needs a paid Alchemy/Infura endpoint. Rate limits and latency slow down test runs.
2. **Slower than local tests** — each fork call fetches state from the RPC. A full test suite can take minutes vs seconds.
3. **State can become stale** — if you fork at "latest", results differ each run as new blocks are produced.
4. **Non-deterministic by default** — without pinning a block number, tests may behave differently over time (contracts upgrade, pools change).
5. **Harder to CI/CD** — requires secrets management for RPC URLs in GitHub Actions.
