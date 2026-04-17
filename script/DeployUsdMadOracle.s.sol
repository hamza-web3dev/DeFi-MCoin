// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Script} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {UsdMadOracle} from "../src/Oracle/UsdMadOracle.sol";

contract DeployUsdMadOracle is Script {
    function run() external returns (UsdMadOracle, HelperConfig) {
        HelperConfig helperConfig = new HelperConfig();
        
        // Deconstruct the struct to grab the owners array and the deployer key
        address [] memory owners = helperConfig.getOwners();
        uint256 deployerKey = helperConfig.getDeployerKey();

        vm.startBroadcast(deployerKey);
        
        // 1. Deploy the contract with the configured owners
        UsdMadOracle usdMad = new UsdMadOracle(owners);

        // 2. Set the initial price using the new Multisig flow
        // Remember: No floats in Solidity. 9.22 * 1e8 = 922000000
        usdMad.proposePrice(922000000);
        usdMad.approvePrice(0); 

        if (block.chainid == 31337) {
            vm.stopBroadcast();
            // If on Anvil, we need 2 approvals (out of 3 owners)
            vm.prank(owners[1]);
            usdMad.approvePrice(0);
            vm.startBroadcast(deployerKey);
        }
        
        // Note: If you are on Anvil with 3 owners, requiredApprovals is 2.
        // You would need to `vm.startBroadcast(ANVIL_KEY_2)` and have them approve it too 
        // before you can call executePrice().
        // For Sepolia (1 owner), `requiredApprovals` is 1, so you can execute immediately.
        
        usdMad.executePrice(0);

        vm.stopBroadcast();

        return (usdMad, helperConfig);
    }
}