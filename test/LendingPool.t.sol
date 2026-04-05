// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import "../src/ERC20Token.sol";
import "../src/LendingPool.sol";

contract LendingPoolTest is Test {
    ERC20Token token;
    LendingPool pool;

    address alice = address(0x1);
    address bob   = address(0x2);
    address liquidator = address(0x99);

    function setUp() public {
        token = new ERC20Token("Token", "TK");
        pool = new LendingPool(address(token));

        token.mint(alice,      2_000e18);
        token.mint(bob,        2_000e18);
        token.mint(liquidator, 10_000e18);
        // Pre-fund pool so borrows can be satisfied
        token.mint(address(pool), 100_000e18);
    }

    // ── Helpers ───────────────────────────────────────────────────────────
    function _deposit(address user, uint256 amt) internal {
        vm.startPrank(user);
        token.approve(address(pool), amt);
        pool.deposit(amt);
        vm.stopPrank();
    }

    function _borrow(address user, uint256 amt) internal {
        vm.prank(user);
        pool.borrow(amt);
    }

    // ── Unit Tests (12) ───────────────────────────────────────────────────

    // 1. Deposit stores balance and updates totalDeposits
    function test_Deposit_UpdatesPosition() public {
        _deposit(alice, 500e18);
        (uint256 dep,,) = pool.positions(alice);
        assertEq(dep, 500e18);
        assertEq(pool.totalDeposits(), 500e18);
    }

    // 2. Zero deposit reverts
    function test_Deposit_Zero_Reverts() public {
        vm.prank(alice);
        vm.expectRevert("Deposit > 0");
        pool.deposit(0);
    }

    // 3. Borrow within 75% LTV succeeds
    function test_Borrow_WithinLTV_Succeeds() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 750e18);
        (, uint256 borrowed,) = pool.positions(alice);
        assertEq(borrowed, 750e18);
    }

    // 4. Borrow exceeding LTV reverts
    function test_Borrow_ExceedsLTV_Reverts() public {
        _deposit(alice, 1000e18);
        vm.prank(alice);
        vm.expectRevert("Exceeds LTV");
        pool.borrow(751e18);
    }

    // 5. Borrow with zero collateral reverts
    function test_Borrow_ZeroCollateral_Reverts() public {
        vm.prank(alice);
        vm.expectRevert("Exceeds LTV");
        pool.borrow(1);
    }

    // 6. Partial repay reduces debt
    function test_Repay_Partial() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 500e18);

        vm.startPrank(alice);
        token.approve(address(pool), 200e18);
        pool.repay(200e18);
        vm.stopPrank();

        (, uint256 borrowed,) = pool.positions(alice);
        assertLe(borrowed, 300e18 + 1e15); // allow for tiny interest
    }

    // 7. Full repay clears debt
    function test_Repay_Full_ClearsDebt() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 500e18);

        vm.startPrank(alice);
        token.approve(address(pool), 600e18); // extra covers interest
        pool.repay(600e18);
        vm.stopPrank();

        (, uint256 borrowed,) = pool.positions(alice);
        assertEq(borrowed, 0);
    }

    // 8. Withdraw reduces deposit
    function test_Withdraw_ReducesDeposit() public {
        _deposit(alice, 1000e18);

        vm.prank(alice);
        pool.withdraw(400e18);

        (uint256 dep,,) = pool.positions(alice);
        assertEq(dep, 600e18);
    }

    // 9. Withdraw with outstanding debt must keep health > 1
    function test_Withdraw_WithDebt_Reverts() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 100e18); 
        
        vm.prank(alice);
        
        vm.expectRevert("Cannot withdraw with active debt");
        pool.withdraw(1); 
    }

    // 10. Interest accrues over time (vm.warp)
    function test_Interest_AccruesOverBlocks() public {
    _deposit(alice, 1000e18);
    _borrow(alice, 500e18);

    vm.roll(block.number + 1000);

    vm.startPrank(alice);
    
    token.approve(address(pool), 1); 
    pool.deposit(1); 
    vm.stopPrank();

    (, uint256 borrowedAfter,) = pool.positions(alice);
    assertGt(borrowedAfter, 500e18);
}

    // 11. Liquidation — health below threshold
    function test_Liquidation_UnhealthyPosition() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 750e18); // maxLTV

        // To make position liquidatable we borrow more via vm.store (cheat)
        // Simulate massive interest: roll far into future
        vm.roll(block.number + 1_000_000);

        // Trigger accrual
        vm.prank(liquidator);
        pool.liquidate(alice);

        (uint256 dep, uint256 bor,) = pool.positions(alice);
        assertEq(dep, 0);
        assertEq(bor, 0);
    }

    // 12. Liquidation of healthy position does nothing
    function test_Liquidation_HealthyPosition_DoesNothing() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 100e18); 

        vm.prank(liquidator);
        
        vm.expectRevert("Position is healthy");
        pool.liquidate(alice);

        (uint256 dep, uint256 bor,) = pool.positions(alice);
        assertEq(dep, 1000e18); 
    }

    // 13. Health factor is max when no debt
    function test_HealthFactor_NoBorrow_IsMax() public {
        _deposit(alice, 1000e18);
        assertEq(pool.healthFactor(alice), type(uint256).max);
    }

    // 14. Health factor decreases as debt increases
    function test_HealthFactor_DecreasesWithBorrow() public {
        _deposit(alice, 1000e18);
        _borrow(alice, 100e18);
        uint256 hf1 = pool.healthFactor(alice);

        _borrow(alice, 400e18);
        uint256 hf2 = pool.healthFactor(alice);

        assertGt(hf1, hf2);
    }
}
