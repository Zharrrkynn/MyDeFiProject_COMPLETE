# AMM Mathematical Analysis
## Task 4 — DeFi Protocol Development

---

## 1. Derivation of the Constant Product Formula

The Automated Market Maker (AMM) implemented here follows the **constant product invariant**:

$$x \cdot y = k$$

where `x` and `y` are the reserves of TokenA and TokenB respectively, and `k` is a constant.

### Why does it work?

The key insight is that the curve `x·y = k` defines a **hyperbola** in reserve space. Any trade moves the pool along this curve, so the product of reserves is always preserved (before fees).

Given a trader sending `Δx` tokens of type A, the output amount `Δy` is derived as:

$$x \cdot y = (x + \Delta x) \cdot (y - \Delta y) = k$$

Solving for `Δy`:

$$\Delta y = y - \frac{k}{x + \Delta x} = \frac{y \cdot \Delta x}{x + \Delta x}$$

This formula guarantees that the pool can **always provide liquidity** — the price rises continuously as the trade size grows, so the reserves never fully deplete.

### Implementation in `getAmountOut`

```solidity
function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut)
    public pure returns (uint256)
{
    uint256 amountInWithFee = amountIn * (10000 - FEE) / 10000; // apply 0.3% fee
    uint256 numerator = amountInWithFee * reserveOut;
    uint256 denominator = reserveIn + amountInWithFee;
    return numerator / denominator;
}
```

This matches the derivation above, with `amountInWithFee` substituted for `Δx`.

---

## 2. How the 0.3% Fee Affects the Invariant k Over Time

When a fee is applied, the effective amount added to the pool is `amountIn × 0.997`. However, the **full** `amountIn` is credited to the reserve. This means:

$$k_{after} = (reserveIn + amountIn) \cdot (reserveOut - amountOut)$$

where `amountOut` was computed using only `0.997 × amountIn`. Because the numerator in the output formula is slightly smaller than it would be without fees:

$$k_{after} > k_{before}$$

The fee is effectively **retained in the pool**, growing `k` with every swap. This acts as accumulated earnings for liquidity providers. Over time, when an LP removes their position, they receive more tokens than they deposited — the difference represents their share of collected fees.

**Numerical example** (reserves = 1000 each, trade = 100 tokens):
- Without fee: `Δy = 100 × 1000 / (1000 + 100) ≈ 90.909`  → k stays at 1,000,000
- With 0.3% fee: `Δy = 99.7 × 1000 / (1000 + 99.7) ≈ 90.644` → k grows to ≈ 1,000,273

---

## 3. Impermanent Loss

### Definition

Impermanent Loss (IL) occurs when the price of a deposited asset changes relative to when it was deposited. An LP would have been better off simply holding the tokens.

### Derivation

Let the initial price ratio be `p₀ = y/x` and the final ratio be `p₁ = r · p₀` (i.e., `r` is the price multiplier).

With constant product, when price changes by factor `r`:
- New reserve of X: `x' = x / √r`
- New reserve of Y: `y' = y · √r`

Value of LP position at new price:
$$V_{LP} = x' \cdot p_1 + y' = \frac{x}{\sqrt{r}} \cdot (r \cdot p_0) + y \cdot \sqrt{r} = 2y\sqrt{r}$$

Value if simply held:
$$V_{hold} = x \cdot p_1 + y = xr p_0 + y = y(r + 1)$$

Impermanent Loss formula:

$$IL = \frac{V_{LP}}{V_{hold}} - 1 = \frac{2\sqrt{r}}{r+1} - 1$$

### IL for a 2× price change (r = 2)

$$IL = \frac{2\sqrt{2}}{2+1} - 1 = \frac{2 \times 1.4142}{3} - 1 = \frac{2.8284}{3} - 1 \approx -0.0572$$

**A 2× price increase results in approximately 5.72% impermanent loss.**

| Price Change (r) | IL |
|---|---|
| 1.25× | −0.6% |
| 1.5× | −2.0% |
| 2× | −5.7% |
| 4× | −20.0% |
| 10× | −42.5% |

IL is "impermanent" because if the price returns to `p₀`, the loss disappears. It only becomes permanent when the LP withdraws while price differs from the deposit price.

---

## 4. Price Impact as a Function of Trade Size

Price impact measures how much a trade moves the effective price. Effective price of a trade of size `Δx` is:

$$P_{eff} = \frac{\Delta y}{\Delta x} = \frac{y}{x + \Delta x}$$

The **spot price** (for infinitesimal trades) is `P_spot = y/x`.

Price impact:

$$\text{Impact} = 1 - \frac{P_{eff}}{P_{spot}} = 1 - \frac{x}{x + \Delta x} = \frac{\Delta x}{x + \Delta x}$$

For a pool with `x = 1000`:
| Trade Size `Δx` | Impact |
|---|---|
| 10 (1%) | 0.99% |
| 50 (5%) | 4.76% |
| 100 (10%) | 9.09% |
| 500 (50%) | 33.3% |

Large trades relative to pool size suffer severe slippage — this is why the contract includes a `minAmountOut` slippage protection parameter.

---

## 5. Comparison: Our AMM vs Uniswap V2

| Feature | Our AMM | Uniswap V2 |
|---|---|---|
| Formula | x·y = k | x·y = k |
| Fee | 0.3% | 0.3% |
| LP tokens | Yes (custom) | Yes (UniswapV2Pair ERC-20) |
| Flash swaps | ❌ | ✅ |
| Price oracles (TWAP) | ❌ | ✅ cumulative price tracking |
| Protocol fee switch | ❌ | ✅ (1/6 of fees to protocol) |
| Factory/Router | ❌ (single pair) | ✅ (factory deploys pairs) |
| Permit (EIP-2612) | ❌ | ✅ |
| Minimum liquidity lock | ❌ | ✅ (1000 wei burned on first deposit) |
| Reentrancy guard | ❌ | ✅ (lock mechanism) |
| Overflow protection | Solidity 0.8 built-in | SafeMath (older versions) |

**Key missing features in our AMM:**
1. **No TWAP oracle** — Uniswap V2 accumulates price-second products, enabling manipulation-resistant on-chain price feeds
2. **No flash loans** — Uniswap V2 allows borrowing reserves within a single transaction with a callback
3. **No reentrancy guard** — a malicious ERC-20 token could re-enter swap/addLiquidity
4. **Single pair only** — Uniswap uses a factory to deploy unlimited pairs
5. **Minimum liquidity** — Uniswap burns 1000 LP tokens on first deposit to prevent price manipulation with dust amounts
