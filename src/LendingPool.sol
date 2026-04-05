// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./ERC20Token.sol";

/**
 * @title LendingPool
 * @notice Simplified lending/borrowing protocol with:
 *   - 75% max LTV (Loan-to-Value)
 *   - Linear interest rate model (0.01% per block)
 *   - Liquidation when health factor < 1e18
 */
contract LendingPool {
    ERC20Token public token;

    uint256 public totalDeposits;
    uint256 public totalBorrows;

    /// @dev Interest rate: 1 = 0.01% per block (1/10000)
    uint256 public constant INTEREST_RATE_PER_BLOCK = 1;
    uint256 public constant LTV_NUMERATOR = 75;
    uint256 public constant LTV_DENOMINATOR = 100;
    uint256 public constant HEALTH_PRECISION = 1e18;

    struct Position {
        uint256 deposited;
        uint256 borrowed;
        uint256 lastBlock;
    }

    mapping(address => Position) public positions;

    event Deposited(address indexed user, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event Liquidated(address indexed user, address indexed liquidator, uint256 debt);

    constructor(address _token) {
        token = ERC20Token(_token);
    }

    // ── Core Functions ────────────────────────────────────────────────────

    function deposit(uint256 amount) external {
        require(amount > 0, "Deposit > 0");
        token.transferFrom(msg.sender, address(this), amount);
        accrueInterest(msg.sender);
        positions[msg.sender].deposited += amount;
        totalDeposits += amount;
        emit Deposited(msg.sender, amount);
    }

    function borrow(uint256 amount) external {
        require(amount > 0, "Borrow > 0");
        accrueInterest(msg.sender);
        uint256 maxBorrow = positions[msg.sender].deposited * LTV_NUMERATOR / LTV_DENOMINATOR;
        require(positions[msg.sender].borrowed + amount <= maxBorrow, "Exceeds LTV");
        positions[msg.sender].borrowed += amount;
        totalBorrows += amount;
        token.transfer(msg.sender, amount);
        emit Borrowed(msg.sender, amount);
    }

    function repay(uint256 amount) external {
        require(amount > 0, "Repay > 0");
        accrueInterest(msg.sender);
        uint256 debt = positions[msg.sender].borrowed;
        uint256 pay = amount > debt ? debt : amount;
        token.transferFrom(msg.sender, address(this), pay);
        positions[msg.sender].borrowed -= pay;
        totalBorrows -= pay;
        emit Repaid(msg.sender, pay);
    }

    function withdraw(uint256 amount) external {
        require(amount > 0, "Withdraw > 0");
        accrueInterest(msg.sender);
        
       
        require(positions[msg.sender].borrowed == 0, "Cannot withdraw with active debt");
        
        require(positions[msg.sender].deposited >= amount, "Not enough deposit");

       
        uint256 newDeposit = positions[msg.sender].deposited - amount;
        uint256 borrowed = positions[msg.sender].borrowed;
        if (borrowed > 0) {
            uint256 newHealth = newDeposit * HEALTH_PRECISION / borrowed;
            require(newHealth > HEALTH_PRECISION, "Health factor too low");
        }

        positions[msg.sender].deposited -= amount;
        totalDeposits -= amount;
        token.transfer(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }

    function liquidate(address user) external {
        accrueInterest(user);
        uint256 hf = healthFactor(user);
        require(hf < HEALTH_PRECISION, "Position is healthy");

        uint256 debt = positions[user].borrowed;
        uint256 collateral = positions[user].deposited;

        // Wipe the position
        totalBorrows -= debt;
        totalDeposits -= collateral;
        positions[user].borrowed = 0;
        positions[user].deposited = 0;

        // Liquidator receives the collateral (simplified — no bonus)
        token.transfer(msg.sender, collateral);
        emit Liquidated(user, msg.sender, debt);
    }

    // ── View Functions ────────────────────────────────────────────────────

    /**
     * @notice Health factor = (deposited * 1e18) / borrowed
     *         Healthy when > 1e18. Returns max uint when no debt.
     */
    function healthFactor(address user) public view returns (uint256) {
        if (positions[user].borrowed == 0) return type(uint256).max;
        return positions[user].deposited * HEALTH_PRECISION / positions[user].borrowed;
    }

    // ── Internal ──────────────────────────────────────────────────────────

    function accrueInterest(address user) internal {
        uint256 blocksPassed = block.number - positions[user].lastBlock;
        if (blocksPassed > 0 && positions[user].borrowed > 0) {
            uint256 interest = positions[user].borrowed
                * INTEREST_RATE_PER_BLOCK
                * blocksPassed
                / 10_000;
            positions[user].borrowed += interest;
            totalBorrows += interest;
        }
        positions[user].lastBlock = block.number;
    }
}
