//SPDX-License-Identifier: MIT

pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {StdInvariant} from "forge-std/StdInvariant.sol";
import {DeployMC} from "../../script/DeployMC.s.sol";
import {MCoin} from "../../src/MCoin.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {MCEngine} from "../../src/MCEngine.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Handler} from "./Handler.t.sol";
import {console} from "forge-std/console.sol";

contract Invariants is StdInvariant, Test {
    DeployMC deployer;
    MCoin mc;
    MCEngine mce;
    HelperConfig config;
    Handler handler;
    address weth;
    address wbtc;

    function setUp() external {
        deployer = new DeployMC();
        (mc, mce, config) = deployer.run();

        (, , weth, wbtc, ) = config.activeNetworkConfig();

        handler = new Handler(mce, mc);
        targetContract(address(handler));
    }

    function invariant_protocolMustHaveMoreValueThanTotalSupply() public view {
        uint256 totalSupply = mc.totalSupply();
        uint256 totalWethDeposited = IERC20(weth).balanceOf(address(mce));
        uint256 totalWbtcDeposited = IERC20(wbtc).balanceOf(address(mce));

        uint256 totalWethInMad = mce.getMadValue(weth, totalWethDeposited);
        uint256 totalWbtcInMad = mce.getMadValue(wbtc, totalWbtcDeposited);

        uint256 totalValue = totalWethInMad + totalWbtcInMad;

        console.log("Total WETH in MAD: ", totalWethInMad);
        console.log("Total WBTC in MAD: ", totalWbtcInMad);
        console.log("Total Supply: ", totalSupply);
        console.log(
            "Total Time Mint is Called: ",
            handler.getTimeMintIsCalled()
        );

        assert(totalValue >= totalSupply);
    }

    function invariant_getterShouldNotRevert() public view {
        mce.getLiquidationBonus();
        mce.getLiquidationPrecision();
        mce.getLiquidationThreshold();
        mce.getMinHealthFactor();
        mce.getPrecision();
        mce.getMc();
        mce.getCollateralTokens();
    }
}
