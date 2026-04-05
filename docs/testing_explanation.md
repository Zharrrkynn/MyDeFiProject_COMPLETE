# Fuzz Testing vs Unit Testing — When to Use Each
## Task 1 — Explanation

---

## Unit Testing

Unit tests verify **specific, known scenarios**. You write explicit inputs and expected outputs. They are the foundation of any test suite.

**When to use unit tests:**
- Verifying specific business logic (e.g., "transfer of 500 tokens reduces balance by exactly 500")
- Testing edge cases you can enumerate (zero amounts, max values, unauthorized callers)
- Documenting expected contract behavior — tests act as living specification
- Regression testing after a bug fix

**Limitations:**
- You can only test what you think of. A developer who writes the bug also writes the unit test — and may not think to test the broken case.
- Poor at finding unexpected interactions between inputs

**Example from our ERC20 tests:**
```solidity
function test_Transfer_RevertsOnInsufficientBalance() public {
    token.mint(alice, 100);
    vm.prank(alice);
    vm.expectRevert("Not enough balance");
    token.transfer(bob, 101); // specific boundary test
}
```

---

## Fuzz Testing

Fuzz testing (property-based testing) lets Foundry **auto-generate thousands of random inputs** and check that invariant properties always hold. Instead of testing "transfer 500 works", you test "for any valid amount, balances are always consistent".

**When to use fuzz tests:**
- Mathematical invariants (e.g., `k` never decreases in an AMM)
- Boundary conditions that are hard to enumerate (integer overflow, rounding)
- Functions with large input spaces (amounts from 0 to 2²⁵⁶−1)
- Finding unexpected reverts under random inputs

**Limitations:**
- Cannot test specific expected values
- May miss edge cases if the fuzzer's random distribution doesn't hit them
- Slower than unit tests

**Example from our AMM tests:**
```solidity
function testFuzz_Swap_KNeverDecreases(uint256 amountIn) public {
    amountIn = bound(amountIn, 1, 100e18);
    // Foundry runs this 256 times with random amountIn values
    uint256 kBefore = amm.reserveA() * amm.reserveB();
    // ... perform swap ...
    assertGe(amm.reserveA() * amm.reserveB(), kBefore);
}
```

---

## Invariant Testing

Invariant tests extend fuzzing to **stateful sequences of transactions**. Foundry calls handler functions in random order, building up contract state over many interactions, then asserts that global properties always hold.

**When to use invariant tests:**
- Protocol-level guarantees (total supply conservation, solvency)
- Properties that must hold across any sequence of operations

**Example — ERC20 total supply invariant:**
```solidity
function invariant_TotalSupplyEqualsGhostMinted() public view {
    // After any sequence of mint/transfer calls:
    assertEq(token.totalSupply(), handler.ghost_totalMinted());
}
```

---

## Summary

| | Unit Tests | Fuzz Tests | Invariant Tests |
|---|---|---|---|
| Input source | Manual | Auto-generated (random) | Random sequences of calls |
| Best for | Known scenarios | Mathematical properties | Protocol-level guarantees |
| Speed | Fast | Medium | Slow |
| Coverage | Known paths only | Wide random coverage | Stateful coverage |
| Difficulty | Low | Medium | High |

**Recommendation:** Use all three. Write unit tests first to document behavior and test specific cases. Add fuzz tests for any function that handles numeric inputs. Add invariant tests for critical protocol properties like total supply conservation or AMM's k invariant.
