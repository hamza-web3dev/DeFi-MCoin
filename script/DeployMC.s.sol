// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {Script} from "forge-std/Script.sol";
import {MCoin} from "../src/MCoin.sol";
import {MCEngine} from "../src/MCEngine.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {TokenMad} from "../src/Oracle/TokenMad.sol";
import {DeployUsdMadOracle} from "./DeployUsdMadOracle.s.sol";
import {UsdMadOracle} from "../src/Oracle/UsdMadOracle.sol";

contract DeployMC is Script {
    address[] public tokenAddresses;
    address[] public priceFeedAddresses;
    TokenMad public tokenMad;
    DeployUsdMadOracle usdMadOracleDeployer;
    UsdMadOracle public usdMad;

    function run() external returns (MCoin, MCEngine, HelperConfig) {
        HelperConfig helperConfig = new HelperConfig();
        HelperConfig.NetworkConfig memory config = helperConfig
            .getActiveNetworkConfig();
        tokenAddresses.push(config.weth);
        tokenAddresses.push(config.wbtc);
        priceFeedAddresses.push(config.wethUsdPriceFeed);
        priceFeedAddresses.push(config.wbtcUsdPriceFeed);

        usdMadOracleDeployer = new DeployUsdMadOracle();
        (usdMad, ) = usdMadOracleDeployer.run();

        vm.startBroadcast(config.deployerKey);
        tokenMad = new TokenMad(usdMad);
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
