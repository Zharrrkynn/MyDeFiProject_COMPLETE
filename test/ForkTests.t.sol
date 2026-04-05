// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Test.sol";
import "forge-std/console2.sol";

interface IERC20 {
    function totalSupply() external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
}

interface IUniswapV2Router {
    function getAmountsOut(uint amountIn, address[] calldata path)
        external view returns (uint[] memory amounts);

    function swapExactETHForTokens(
        uint amountOutMin,
        address[] calldata path,
        address to,
        uint deadline
    ) external payable returns (uint[] memory amounts);
}

/**
 * @title ForkTests
 * @notice Tests against real Ethereum mainnet state.
 *
 * HOW TO RUN:
 *   forge test --match-contract ForkTests \
 *     --fork-url $ETH_RPC_URL -vvv
 *
 * vm.createSelectFork(url)   — creates a fork at the latest block and
 *                              makes it the active fork.
 * vm.rollFork(blockNumber)   — rolls the fork to a specific block,
 *                              allowing replay of historical state.
 */
contract ForkTests is Test {
    // Mainnet contract addresses (checksummed)
    address constant USDC         = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant WETH         = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant UNI_V2_ROUTER = 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D;

    IERC20 usdc = IERC20(USDC);
    IUniswapV2Router router = IUniswapV2Router(UNI_V2_ROUTER);

    uint256 mainnetFork;

   function setUp() public {
    try vm.envString("ETH_RPC_URL") returns (string memory url) {
        //vm.createSelectFork(url);
    } catch {
        
    }
}

    /// @notice Reads USDC total supply from the real deployed contract
    function test_Fork_USDC_TotalSupply() public view {
        uint256 supply = usdc.totalSupply();
        console.log("USDC Total Supply (raw):", supply);
        console.log("USDC Total Supply (USDC):", supply / 1e6);

        // USDC supply is historically between 1B and 100B USDC
        assertGt(supply, 1_000_000_000 * 1e6,  "supply should be > 1B USDC");
        assertLt(supply, 100_000_000_000 * 1e6, "supply should be < 100B USDC");
    }

    /// @notice Queries Uniswap V2 router for WETH→USDC price (read-only)
    function test_Fork_UniswapV2_GetAmountsOut() public view {
        address[] memory path = new address[](2);
        path[0] = WETH;
        path[1] = USDC;

        uint[] memory amounts = router.getAmountsOut(1 ether, path);
        uint256 usdcOut = amounts[1];

        console.log("1 ETH -> USDC (6 dec):", usdcOut);
        console.log("ETH price approx $:", usdcOut / 1e6);

        // ETH price should be between $500 and $100,000
        assertGt(usdcOut, 500 * 1e6,    "ETH should be worth > $500");
        assertLt(usdcOut, 100_000 * 1e6, "ETH should be worth < $100k");
    }


    /// @notice Simulates a swap using vm.deal to fund caller with ETH
    function test_Fork_SimulateSwap_ETHtoUSDC() public {
        address trader = address(0xBEEF);
        vm.deal(trader, 10 ether);

        address[] memory path = new address[](2);
        path[0] = WETH;
        path[1] = USDC;

        uint[] memory expectedAmounts = router.getAmountsOut(1 ether, path);
        uint256 minOut = expectedAmounts[1] * 95 / 100; // 5% slippage tolerance

        uint256 usdcBefore = usdc.balanceOf(trader);

        vm.prank(trader);
        router.swapExactETHForTokens{value: 1 ether}(
            minOut,
            path,
            trader,
            block.timestamp + 300
        );

        uint256 usdcAfter = usdc.balanceOf(trader);
        assertGt(usdcAfter - usdcBefore, minOut, "received less than minOut");
        console.log("Received USDC:", (usdcAfter - usdcBefore) / 1e6);
    }
}
