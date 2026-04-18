// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {Test, console} from "forge-std/Test.sol";
import {UsdMadOracle} from "../../src/Oracle/UsdMadOracle.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {DeployUsdMadOracle} from "../../script/DeployUsdMadOracle.s.sol";
import {TokenMad} from "../../src/Oracle/TokenMad.sol";
import {
    AggregatorV3Interface
} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

contract UsdMadOracleTest is Test {

    UsdMadOracle oracle;
    DeployUsdMadOracle deployer;
    HelperConfig config;
    TokenMad tokenMad;

    address weth;
    address wbtc;

    HelperConfig.NetworkConfig networkConfig;

    function setUp() public {
        deployer = new DeployUsdMadOracle();
        (oracle, config) = deployer.run();

        networkConfig = config.getActiveNetworkConfig();
        weth = networkConfig.weth;
        wbtc = networkConfig.wbtc;

        tokenMad = new TokenMad(oracle);
    }

    function testGetPriceOfTokenInMad() public {
        int256 wethPrice = tokenMad.getPrice(AggregatorV3Interface(networkConfig.wethUsdPriceFeed));
        int256 wbtcPrice = tokenMad.getPrice(AggregatorV3Interface(networkConfig.wbtcUsdPriceFeed));

        uint256 convertionRate = oracle.getPrice();

        assertEq(wethPrice, 2000*1e8 * int256(convertionRate) / 1e8);
        assertEq(wbtcPrice, 1000*1e8 * int256(convertionRate) / 1e8);
    }
}