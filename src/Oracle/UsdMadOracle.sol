// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

contract UsdMadOracle {
    error UsdMadOracle__NotAuthorizedToUpdateThePrice();

    address public owner;
    uint256 public price; // e.g. 1 USD = 10 MAD (scaled)

    constructor() {
        owner = msg.sender;
    }

    /*
     * The price should be written *1e8, for decimals to be counted!
     */
    function updatePrice(uint256 _price) external {
        if (msg.sender != owner) {
            revert UsdMadOracle__NotAuthorizedToUpdateThePrice();
        }
        price = _price;
    }

    function getPrice() external view returns (uint256) {
        return price;
    }
}
