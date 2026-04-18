// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {MCoin} from "../../src/MCoin.sol";
import {Test, console} from "forge-std/Test.sol";
import {StdCheats} from "forge-std/StdCheats.sol";

contract MCoinTest is StdCheats, Test {
    MCoin mc;

    function setUp() public {
        mc = new MCoin();
    }

    /*//////////////////////////////////////////////////////////////
                                MINTTEST
    //////////////////////////////////////////////////////////////*/

    function testMustMintMoreThanZero() public {
        vm.prank(mc.owner());
        vm.expectRevert(
            MCoin
                .MCoin__MustBeMoreThanZero
                .selector
        );
        mc.mint(address(this), 0);
    }

    function testCantMintToZeroAddress() public {
        vm.startPrank(mc.owner());
        vm.expectRevert(
            MCoin
                .MCoin__NotZeroAddress
                .selector
        );
        mc.mint(address(0), 100);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                                BURNTEST
    //////////////////////////////////////////////////////////////*/

    function testMustBurnMoreThanZero() public {
        vm.startPrank(mc.owner());
        mc.mint(address(this), 100);
        vm.expectRevert(
            MCoin
                .MCoin__MustBeMoreThanZero
                .selector
        );
        mc.burn(0);
        vm.stopPrank();
    }

    function testCantBurnMoreThanYouHave() public {
        vm.startPrank(mc.owner());
        mc.mint(address(this), 100);
        vm.expectRevert(
            MCoin
                .MCoin__BurnAmountExceedsBalance
                .selector
        );
        mc.burn(101);
        vm.stopPrank();
    }
}
