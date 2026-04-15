// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {OracleLib} from "../libraries/OracleLib.sol";
import {
    AggregatorV3Interface
} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {UsdMadOracle} from "./UsdMadOracle.sol";

contract TokenMad {
    using OracleLib for AggregatorV3Interface;

    UsdMadOracle public usdMadOracle;

    AggregatorV3Interface public priceFeed;

    constructor(address _priceFeed, address _usdMadOracle) {
        priceFeed = AggregatorV3Interface(_priceFeed);
        usdMadOracle = UsdMadOracle(_usdMadOracle);
    }

    function getPrice() external view returns (int256) {
        (, int256 priceInUsd, , , ) = priceFeed.staleCheckLatestRoundData();
        uint256 convertionRate = usdMadOracle.getPrice();

        return (priceInUsd * int256(convertionRate)) / 1e8;
    }
}
