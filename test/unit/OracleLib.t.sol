// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {Test, console} from "forge-std/Test.sol";
import {MockV3Aggregator} from "@chainlink/contracts/src/v0.8/tests/MockV3Aggregator.sol";
import {OracleLib} from "../../src/libraries/OracleLib.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

contract OracleLibTest is Test {
    using OracleLib for AggregatorV3Interface;

    MockV3Aggregator public aggregator;
    uint8 public constant DECIMALS = 8;
    int256 public constant INITIAL_ANSWER = 2000e8;

    function setUp() public {
        aggregator = new MockV3Aggregator(DECIMALS, INITIAL_ANSWER);
    }

    function dummyCheckStalePrice() public view {
        AggregatorV3Interface(address(aggregator)).staleCheckLatestRoundData();
    }

    function testPriceRevertsOnStaleCheck() public {
        // Arrange
        // The aggregator gets updated with modern block.timestamp upon creation.
        // We fast-forward time by more than 3 hours (10800 seconds)
        vm.warp(block.timestamp + 4 hours);

        // Act / Assert
        vm.expectRevert(OracleLib.OracleLib__StalePrice.selector);
        this.dummyCheckStalePrice();
    }

    function testPriceDoesNotRevertOnValidCheck() public {
        // Arrange
        // Fast forward less than 3 hours
        vm.warp(block.timestamp + 1 hours);

        // Act / Assert
        (
            ,
            int256 answer,
            ,
            ,
            
        ) = AggregatorV3Interface(address(aggregator)).staleCheckLatestRoundData();

        // If it doesn't revert, test passes
        assertEq(answer, INITIAL_ANSWER);
    }
}
