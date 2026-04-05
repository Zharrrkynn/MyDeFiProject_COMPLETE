// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "forge-std/Script.sol";
import "../src/ERC20Token.sol";
import "../src/AMM.sol";
import "../src/LendingPool.sol";

contract DeployScript is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerKey);

        ERC20Token tokenA = new ERC20Token("Token A", "TKA");
        ERC20Token tokenB = new ERC20Token("Token B", "TKB");
        AMM amm = new AMM(address(tokenA), address(tokenB));
        LendingPool lendingPool = new LendingPool(address(tokenA));

        console.log("TokenA:", address(tokenA));
        console.log("TokenB:", address(tokenB));
        console.log("AMM:   ", address(amm));
        console.log("LendingPool:", address(lendingPool));

        vm.stopBroadcast();
    }
}
