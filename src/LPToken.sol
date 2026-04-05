// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./ERC20Token.sol";

contract LPToken is ERC20Token {
    constructor() ERC20Token("LP Token", "LPT") {}

    function mint(address to, uint256 amount) public override {
        super.mint(to, amount);
    }

    function burn(address from, uint256 amount) external {
        require(balanceOf[from] >= amount, "Not enough LP tokens");
        balanceOf[from] -= amount;
        totalSupply -= amount;
        emit Transfer(from, address(0), amount);
    }
}