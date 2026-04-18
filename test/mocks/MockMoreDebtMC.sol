// SPDX-License-Identifier: MIT

// This is considered an Exogenous, Decentralized, Anchored (pegged), Crypto Collateralized low volitility coin

// Layout of Contract:
// version
// imports
// errors
// interfaces, libraries, contracts
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions

pragma solidity ^0.8.18;

import {
    ERC20Burnable,
    ERC20
} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {
    MockV3Aggregator
} from "@chainlink/contracts/src/v0.8/tests/MockV3Aggregator.sol";

/*
* This contract is meant to be owned by MCEngine. It is a ERC20 token that can be minted and burned by the
MCEngine smart contract.
 */
contract MockMoreDebtMC is ERC20Burnable, Ownable {
    error MCoin__AmountMustBeMoreThanZero();
    error MCoin__BurnAmountExceedsBalance();
    error MCoin__NotZeroAddress();

    address mockAggregator;

    /*
    In future versions of OpenZeppelin contracts package, Ownable must be declared with an address of the contract owner
    as a parameter.
    For example:
    constructor() ERC20("MCoin", "MC") Ownable(0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266) {}
    */
    constructor(
        address _mockAggregator
    ) ERC20("MCoin", "MC") Ownable(msg.sender) {
        mockAggregator = _mockAggregator;
    }

    function burn(uint256 _amount) public override onlyOwner {
        // We crash the price
        MockV3Aggregator(mockAggregator).updateAnswer(1);
        uint256 balance = balanceOf(msg.sender);
        if (_amount <= 0) {
            revert MCoin__AmountMustBeMoreThanZero();
        }
        if (balance < _amount) {
            revert MCoin__BurnAmountExceedsBalance();
        }
        super.burn(_amount);
    }

    function mint(
        address _to,
        uint256 _amount
    ) external onlyOwner returns (bool) {
        if (_to == address(0)) {
            revert MCoin__NotZeroAddress();
        }
        if (_amount <= 0) {
            revert MCoin__AmountMustBeMoreThanZero();
        }
        _mint(_to, _amount);
        return true;
    }
}
