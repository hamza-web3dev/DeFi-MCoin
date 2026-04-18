//SPDX-License-Identifier: MIT

pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {MCEngine} from "../../src/MCEngine.sol";
import {MCoin} from "../../src/MCoin.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {console} from "forge-std/console.sol";

contract Handler is Test {
    MCEngine public mce;
    MCoin public mc;
    ERC20Mock weth;
    ERC20Mock wbtc;

    address[] UsersWhoDeposited;

    uint256 MAX_DEPOSIT_SIZE = type(uint96).max;

    uint256 public timesMintIsCalled;

    constructor(MCEngine _mce, MCoin _mc) {
        mce = _mce;
        mc = _mc;

        address[] memory collateralTokens = mce.getCollateralTokens();

        weth = ERC20Mock(collateralTokens[0]);
        wbtc = ERC20Mock(collateralTokens[1]);
    }

    function depositCollateral(uint256 collateralSeed, uint256 amount) public {
        ERC20Mock collateral = _collateralSeedToAddress(collateralSeed);

        amount = bound(amount, 1, MAX_DEPOSIT_SIZE);

        vm.startPrank(msg.sender);
        collateral.mint(msg.sender, amount);
        collateral.approve(address(mce), amount);
        mce.depositCollateral(address(collateral), amount);
        vm.stopPrank();
        UsersWhoDeposited.push(msg.sender);
    }

    function mintMc(uint256 amount, uint256 addressSeed) public {
        if (UsersWhoDeposited.length == 0) {
            return;
        }

        address sender = UsersWhoDeposited[
            addressSeed % UsersWhoDeposited.length
        ];
        (uint256 totalMcMinted, uint256 totalCollateralValueInUsd) = mce
            .getAccountInformation(sender);

        int256 maxMcToMint = (int256(totalCollateralValueInUsd) / 5) -
            int256(totalMcMinted);
        if (maxMcToMint < 0) {
            return;
        }

        amount = bound(amount, 0, uint256(maxMcToMint));
        if (amount == 0) {
            return;
        }
        timesMintIsCalled += 1;
        vm.startPrank(sender);
        mce.mintMc(amount);
        vm.stopPrank();
    }

    function redeemCollateral(
        uint256 collateralSeed,
        uint256 amountCollateral,
        uint256 addressSeed
    ) public {
        if (UsersWhoDeposited.length == 0) {
            return;
        }

        address sender = UsersWhoDeposited[
            addressSeed % UsersWhoDeposited.length
        ];
        (uint256 totalMcMinted, uint256 totalCollateralValueInUsd) = mce
            .getAccountInformation(sender);

        ERC20Mock collateral = _collateralSeedToAddress(collateralSeed);

        int256 maxCollateralToRedeemInUsd = int256(totalCollateralValueInUsd) -
            (int256(totalMcMinted) * 2);
        if (maxCollateralToRedeemInUsd <= 0) {
            return;
        }
        uint256 maxCollateralToRedeem = mce.getTokenAmountFromMad(
            address(collateral),
            uint256(maxCollateralToRedeemInUsd)
        );

        uint256 maxCollateralUserHas = mce.getCollateralValue(
            sender,
            address(collateral)
        );
        if (maxCollateralUserHas < maxCollateralToRedeem) {
            maxCollateralToRedeem = maxCollateralUserHas;
        }

        amountCollateral = bound(amountCollateral, 0, maxCollateralToRedeem);
        if (amountCollateral == 0) {
            return;
        }

        vm.startPrank(sender);
        mce.redeemCollateral(address(collateral), amountCollateral);
        vm.stopPrank();
    }

    function _collateralSeedToAddress(
        uint256 collateralSeed
    ) private view returns (ERC20Mock) {
        // Convert the collateral seed to an address
        if (collateralSeed % 2 == 0) {
            return weth; // Replace with actual WETH address
        } else {
            return wbtc; // Replace with actual WBTC address
        }
    }

    function getTimeMintIsCalled() public view returns (uint256) {
        return timesMintIsCalled;
    }
}
