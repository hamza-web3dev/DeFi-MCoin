// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {Script} from "forge-std/Script.sol";
import {MCoin} from "../src/MCoin.sol";
import {MCEngine} from "../src/MCEngine.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {TokenMad} from "../src/Oracle/TokenMad.sol";
import {UsdMadOracle} from "../src/Oracle/UsdMadOracle.sol";

contract DeployMC is Script {
    address[] public tokenAddresses;
    address[] public priceFeedAddresses;
    TokenMad public tokenMad;

    function run()
        external
        returns (MCoin, MCEngine, HelperConfig)
    {
        HelperConfig helperConfig = new HelperConfig();
        (
            address wethUsdPriceFeed,
            address wbtcUsdPriceFeed,
            address weth,
            address wbtc,
            UsdMadOracle usdMad,
            uint256 deployerKey
        ) = helperConfig.activeNetworkConfig();
        tokenAddresses.push(weth);
        tokenAddresses.push(wbtc);
        priceFeedAddresses.push(wethUsdPriceFeed);
        priceFeedAddresses.push(wbtcUsdPriceFeed);

        tokenMad = new TokenMad(usdMad);

        vm.startBroadcast(deployerKey);
        MCoin mc = new MCoin();
        MCEngine mcEngine = new MCEngine(
            tokenAddresses,
            priceFeedAddresses,
            tokenMad,
            address(mc)
        );

        mc.transferOwnership(address(mcEngine));
        vm.stopBroadcast();
        return (mc, mcEngine, helperConfig);
    }
}
