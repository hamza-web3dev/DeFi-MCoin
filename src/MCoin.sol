// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {ERC20Burnable, ERC20} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title MCoin: Moroccan Stable Coin
 * @author Hamza Mantrach
 * @notice This is the implementation of the MCoin contract, which is a stablecoin pegged to the Moroccan Dirham. The contract is designed to
 * be decentralized and collateralized, allowing users to mint and burn MCoin tokens.
 */
contract MCoin is ERC20Burnable, Ownable {
    error MCoin__MustBeMoreThanZero();
    error MCoin__BurnAmountExceedsBalance();
    error MCoin__NotZeroAddress();

    constructor() ERC20("MCoin", "MC") Ownable(msg.sender) {
        // The constructor initializes the ERC20 token with the name "MCoin" and symbol "MC".
    }

    function burn(uint256 _amount) public override onlyOwner {
        // The burn function allows the owner of the contract to burn a specified amount of MC tokens from their balance.
        uint256 ownerBalance = balanceOf(msg.sender);
        if (_amount <= 0) {
            revert MCoin__MustBeMoreThanZero();
        }
        if (ownerBalance < _amount) {
            revert MCoin__BurnAmountExceedsBalance();
        }
        super.burn(_amount);
    }

    function mint(address _to, uint256 _amount) external onlyOwner returns (bool) {
        if (_to == address(0)) {
            revert MCoin__NotZeroAddress();
        }
        if (_amount <= 0) {
            revert MCoin__MustBeMoreThanZero();
        }
        _mint(_to, _amount);
        return true;
    }
}
