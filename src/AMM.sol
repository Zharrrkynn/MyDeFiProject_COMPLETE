// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./ERC20Token.sol";
import "./LPToken.sol";

contract AMM {
    ERC20Token public tokenA;
    ERC20Token public tokenB;
    LPToken public lpToken;

    uint256 public reserveA;
    uint256 public reserveB;
    uint256 public constant FEE = 30; // 0.3% fee (30/10000)

    event LiquidityAdded(address indexed provider, uint256 amountA, uint256 amountB, uint256 lpMinted);
    event LiquidityRemoved(address indexed provider, uint256 amountA, uint256 amountB, uint256 lpBurned);
    event Swap(address indexed sender, address tokenIn, uint256 amountIn, uint256 amountOut);

    constructor(address _tokenA, address _tokenB) {
        tokenA = ERC20Token(_tokenA);
        tokenB = ERC20Token(_tokenB);
        lpToken = new LPToken();
    }

    function addLiquidity(uint256 amountA, uint256 amountB) external {
        require(amountA > 0 && amountB > 0, "Amounts must be > 0");
        tokenA.transferFrom(msg.sender, address(this), amountA);
        tokenB.transferFrom(msg.sender, address(this), amountB);

        uint256 lpMinted;
        if (lpToken.totalSupply() == 0) {
            lpMinted = sqrt(amountA * amountB);
        } else {
            lpMinted = min(amountA * lpToken.totalSupply() / reserveA, amountB * lpToken.totalSupply() / reserveB);
        }
        lpToken.mint(msg.sender, lpMinted);

        reserveA += amountA;
        reserveB += amountB;

        emit LiquidityAdded(msg.sender, amountA, amountB, lpMinted);
    }

    function removeLiquidity(uint256 lpAmount) external {
        require(lpAmount > 0, "LP amount must be > 0");
        uint256 amountA = lpAmount * reserveA / lpToken.totalSupply();
        uint256 amountB = lpAmount * reserveB / lpToken.totalSupply();

        lpToken.burn(msg.sender, lpAmount);
        reserveA -= amountA;
        reserveB -= amountB;

        tokenA.transfer(msg.sender, amountA);
        tokenB.transfer(msg.sender, amountB);

        emit LiquidityRemoved(msg.sender, amountA, amountB, lpAmount);
    }

    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) public pure returns (uint256) {
        uint256 amountInWithFee = amountIn * (10000 - FEE) / 10000;
        uint256 numerator = amountInWithFee * reserveOut;
        uint256 denominator = reserveIn + amountInWithFee;
        return numerator / denominator;
    }

    function swap(address tokenIn, uint256 amountIn, uint256 minAmountOut) external {
        require(amountIn > 0, "AmountIn must be > 0");

        if (tokenIn == address(tokenA)) {
            tokenA.transferFrom(msg.sender, address(this), amountIn);
            uint256 amountOut = getAmountOut(amountIn, reserveA, reserveB);
            require(amountOut >= minAmountOut, "Slippage exceeded");
            reserveA += amountIn;
            reserveB -= amountOut;
            tokenB.transfer(msg.sender, amountOut);
            emit Swap(msg.sender, tokenIn, amountIn, amountOut);
        } else if (tokenIn == address(tokenB)) {
            tokenB.transferFrom(msg.sender, address(this), amountIn);
            uint256 amountOut = getAmountOut(amountIn, reserveB, reserveA);
            require(amountOut >= minAmountOut, "Slippage exceeded");
            reserveB += amountIn;
            reserveA -= amountOut;
            tokenA.transfer(msg.sender, amountOut);
            emit Swap(msg.sender, tokenIn, amountIn, amountOut);
        } else {
            revert("Invalid tokenIn");
        }
    }

    function sqrt(uint y) internal pure returns (uint z) {
        if (y > 3) {
            z = y;
            uint x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }

    function min(uint x, uint y) internal pure returns (uint) {
        return x < y ? x : y;
    }
}