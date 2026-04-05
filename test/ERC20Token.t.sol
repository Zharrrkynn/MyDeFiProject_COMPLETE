// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import "forge-std/StdInvariant.sol";
import "../src/ERC20Token.sol";

// Handler contract for invariant testing
contract ERC20Handler is Test {
    ERC20Token public token;
    address[] public actors;
    uint256 public ghost_totalMinted;
    uint256 public ghost_totalBurned;

    constructor(ERC20Token _token) {
        token = _token;
        actors.push(address(0x1));
        actors.push(address(0x2));
        actors.push(address(0x3));
    }

    function mint(uint256 actorSeed, uint256 amount) public {
        amount = bound(amount, 1, 1e24);
        address to = actors[actorSeed % actors.length];
        token.mint(to, amount);
        ghost_totalMinted += amount;
    }

    function transfer(uint256 fromSeed, uint256 toSeed, uint256 amount) public {
        address from = actors[fromSeed % actors.length];
        address to = actors[toSeed % actors.length];
        uint256 bal = token.balanceOf(from);
        if (bal == 0) return;
        amount = bound(amount, 1, bal);
        vm.prank(from);
        token.transfer(to, amount);
    }
}

contract ERC20TokenTest is Test {
    ERC20Token token;
    address alice = address(0x1);
    address bob = address(0x2);
    address charlie = address(0x3);
    ERC20Handler handler;

    function setUp() public {
        token = new ERC20Token("Test Token", "TT");
        handler = new ERC20Handler(token);
        targetContract(address(handler));
    }

    // ── Unit Tests (12) ───────────────────────────────────────────────────

    function test_Mint_IncreasesTotalSupplyAndBalance() public {
        token.mint(alice, 1000);
        assertEq(token.balanceOf(alice), 1000);
        assertEq(token.totalSupply(), 1000);
    }

    function test_Mint_MultipleTimes_Accumulates() public {
        token.mint(alice, 500);
        token.mint(alice, 500);
        assertEq(token.balanceOf(alice), 1000);
        assertEq(token.totalSupply(), 1000);
    }

    function test_Transfer_MovesTokens() public {
        token.mint(alice, 1000);
        vm.prank(alice);
        token.transfer(bob, 400);
        assertEq(token.balanceOf(alice), 600);
        assertEq(token.balanceOf(bob), 400);
    }

    function test_Transfer_RevertsOnInsufficientBalance() public {
        token.mint(alice, 100);
        vm.prank(alice);
        vm.expectRevert("Not enough balance");
        token.transfer(bob, 101);
    }

    function test_Transfer_ZeroAmount_Succeeds() public {
        token.mint(alice, 100);
        vm.prank(alice);
        token.transfer(bob, 0);
        assertEq(token.balanceOf(alice), 100);
    }

    function test_Approve_SetsAllowance() public {
        vm.prank(alice);
        token.approve(bob, 500);
        assertEq(token.allowance(alice, bob), 500);
    }

    function test_Approve_OverwritesPrevious() public {
        vm.prank(alice);
        token.approve(bob, 500);
        vm.prank(alice);
        token.approve(bob, 200);
        assertEq(token.allowance(alice, bob), 200);
    }

    function test_TransferFrom_MovesTokensAndDecreasesAllowance() public {
        token.mint(alice, 1000);
        vm.prank(alice);
        token.approve(bob, 400);
        vm.prank(bob);
        token.transferFrom(alice, charlie, 400);
        assertEq(token.balanceOf(alice), 600);
        assertEq(token.balanceOf(charlie), 400);
        assertEq(token.allowance(alice, bob), 0);
    }

    function test_TransferFrom_RevertsOnInsufficientAllowance() public {
        token.mint(alice, 1000);
        vm.prank(alice);
        token.approve(bob, 100);
        vm.prank(bob);
        vm.expectRevert("Allowance exceeded");
        token.transferFrom(alice, charlie, 101);
    }

    function test_TransferFrom_RevertsOnInsufficientBalance() public {
        token.mint(alice, 50);
        vm.prank(alice);
        token.approve(bob, 500);
        vm.prank(bob);
        vm.expectRevert("Not enough balance");
        token.transferFrom(alice, charlie, 51);
    }

    function test_Metadata_NameAndSymbol() public view {
        assertEq(token.name(), "Test Token");
        assertEq(token.symbol(), "TT");
        assertEq(token.decimals(), 18);
    }

    function test_Transfer_ToSelf_BalanceUnchanged() public {
        token.mint(alice, 1000);
        vm.prank(alice);
        token.transfer(alice, 400);
        assertEq(token.balanceOf(alice), 1000);
    }

    // ── Fuzz Tests ────────────────────────────────────────────────────────

    function testFuzz_Transfer_ConsistentBalances(uint256 amount) public {
        amount = bound(amount, 0, 1e24);
        token.mint(alice, 1e24);
        uint256 aliceBefore = token.balanceOf(alice);
        uint256 bobBefore = token.balanceOf(bob);
        vm.prank(alice);
        token.transfer(bob, amount);
        assertEq(token.balanceOf(alice), aliceBefore - amount);
        assertEq(token.balanceOf(bob), bobBefore + amount);
        assertEq(token.totalSupply(), 1e24);
    }

    function testFuzz_Approve_AnyAmount(uint256 amount) public {
        vm.prank(alice);
        token.approve(bob, amount);
        assertEq(token.allowance(alice, bob), amount);
    }

    // ── Invariant Tests ───────────────────────────────────────────────────

    /// @notice Total supply must always equal the sum of all minted tokens
    function invariant_TotalSupplyEqualsGhostMinted() public view {
        assertEq(token.totalSupply(), handler.ghost_totalMinted() - handler.ghost_totalBurned());
    }

    /// @notice No individual balance can exceed total supply
    function invariant_NoBalanceExceedsTotalSupply() public view {
        address[3] memory actors_ = [address(0x1), address(0x2), address(0x3)];
        for (uint i = 0; i < actors_.length; i++) {
            assertLe(token.balanceOf(actors_[i]), token.totalSupply());
        }
    }
}
