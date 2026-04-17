// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {Script} from "forge-std/Script.sol";
import {MockV3Aggregator} from "@chainlink/contracts/src/v0.8/tests/MockV3Aggregator.sol";
import {ERC20Mock} from "../test/mocks/ERC20Mock.sol";

contract HelperConfig is Script {
    struct NetworkConfig {
        address wethUsdPriceFeed;
        address wbtcUsdPriceFeed;
        address weth;
        address wbtc;
        address[] owners;
        uint256 deployerKey;
    }


    // Standard Anvil Private Keys
    uint256 public constant DEFAULT_ANVIL_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    uint256 public constant ANVIL_KEY_2 = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
    uint256 public constant ANVIL_KEY_3 = 0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a;
    NetworkConfig public activeNetworkConfig;

    constructor() {
        if (block.chainid == 11155111) {
            activeNetworkConfig = getSepoliaEthConfig();
        } else {
            activeNetworkConfig = getOrCreateAnvilConfig();
        }

    }

    function getSepoliaEthConfig() public view returns (NetworkConfig memory) {
        address[] memory sepoliaOwners = new address[](1);
        sepoliaOwners[0] = vm.addr(vm.envUint("PRIVATE_KEY"));
        return NetworkConfig({
            wethUsdPriceFeed: 0x694AA1769357215DE4FAC081bf1f309aDC325306,
            wbtcUsdPriceFeed: 0x1b44F3514812d835EB1BDB0acB33d3fA3351Ee43,
            weth: 0xdd13E55209Fd76AfE204dBda4007C227904f0a81,
            wbtc: 0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063,
            owners: sepoliaOwners,
            deployerKey: vm.envUint("PRIVATE_KEY")
        });
    }

    function getOrCreateAnvilConfig() public returns (NetworkConfig memory) {
        if (activeNetworkConfig.wethUsdPriceFeed != address(0)) {
            return activeNetworkConfig;
        }

        // If we are on anvil, we deploy mocks
        vm.startBroadcast();
        MockV3Aggregator mockWethUsdPriceFeed = new MockV3Aggregator(8, 2000e8);
        MockV3Aggregator mockWbtcUsdPriceFeed = new MockV3Aggregator(8, 1000e8);
        ERC20Mock wethMock = new ERC20Mock("WETH", "WETH", msg.sender, 1000e8);
        ERC20Mock wbtcMock = new ERC20Mock("WBTC", "WBTC", msg.sender, 1000e8);
        vm.stopBroadcast();

        address[] memory anvilOwners = new address[](3);
        anvilOwners[0] = vm.addr(DEFAULT_ANVIL_KEY);
        anvilOwners[1] = vm.addr(ANVIL_KEY_2);
        anvilOwners[2] = vm.addr(ANVIL_KEY_3);

        activeNetworkConfig = NetworkConfig({
            wethUsdPriceFeed: address(mockWethUsdPriceFeed),
            wbtcUsdPriceFeed: address(mockWbtcUsdPriceFeed),
            weth: address(wethMock),
            wbtc: address(wbtcMock),
            owners: anvilOwners,
            deployerKey: DEFAULT_ANVIL_KEY
        });

        return activeNetworkConfig;
    }

    function getOwners() public view returns (address[] memory) {
        return activeNetworkConfig.owners;
    }

    function getDeployerKey() public view returns (uint256) {
        return activeNetworkConfig.deployerKey;
    }

    function getActiveNetworkConfig() public view returns (NetworkConfig memory) {
        return activeNetworkConfig;
    }
}
