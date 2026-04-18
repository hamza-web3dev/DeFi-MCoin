// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {console} from "forge-std/console.sol";

contract UsdMadOracle {
    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    error UsdMadOracle__NotAuthorizedToUpdateThePrice();
    error UsdMadOracle__NotOwner();
    error UsdMadOracle__OwnerHasAlreadyApproved();
    error UsdMadOracle__AlreadyExecuted();
    error UsdMadOracle__NotEnoughApprovals();
    error UsdMadOracle__InvalidOwners();
    error UsdMadOracle__InvalidId();
    error UsdMadOracle__InvalidAddress();
    error UsdMadOracle__DuplicateOwner();
    error UsdMadOracle__NotAnOwner();
    error UsdMadOracle__CannotRemoveLastOwner();
    error UsdMadOracle__EpochChanged();
    error UsdMadOracle__InvalidPrice();
    
    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/
    event PriceProposed(uint256 indexed proposalId, uint256 price);
    event PriceApproved(address indexed owner, uint256 indexed proposalId);
    event PriceUpdated(uint256 price);

    event OwnerProposed(uint256 indexed proposalId, address indexed newOwner);
    event OwnerApproved(address indexed owner, uint256 indexed proposalId);
    event OwnerAdded(address indexed newOwner);
    
    event OwnerRemoved(address indexed removedOwner);

    event OwnerRemovalProposed(uint256 indexed proposalId, address indexed ownerToRemove);
    event OwnerRemovalApproved(address indexed owner, uint256 indexed proposalId);
    
    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/
    address[] public owners;
    mapping(address => bool) public isOwner;
    uint256 public requiredApprovals;
    uint256 public currentEpoch;

    uint256 public price;

    struct PriceProposal {
        uint256 price;
        uint256 approvals;
        uint256 epoch;
        bool executed;
    }

    struct OwnerProposal {
        address owner;
        uint256 approvals;
        uint256 epoch;
        bool executed;
    }

    struct RemoveOwnerProposal {
        address ownerToRemove;
        uint64 approvals;
        uint256 epoch;
        bool executed;
    }

    

    PriceProposal[] public priceProposals;
    OwnerProposal[] public ownerProposals;
    RemoveOwnerProposal[] public removeOwnerProposals;
    
    mapping(uint256 => mapping(address => bool)) public removeOwnerApproved;
    mapping(uint256 => mapping(address => bool)) public priceApproved;
    mapping(uint256 => mapping(address => bool)) public ownerApproved;

    /*//////////////////////////////////////////////////////////////
                                MODIFIERS
    //////////////////////////////////////////////////////////////*/
    modifier onlyOwner() {
        if (!isOwner[msg.sender]) revert UsdMadOracle__NotOwner();
        _;
    }

    /*//////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor(address[] memory _owners) {
        if (_owners.length == 0) revert UsdMadOracle__InvalidOwners();

        for (uint256 i = 0; i < _owners.length; i++) {
            if (_owners[i] == address(0)) revert UsdMadOracle__InvalidAddress();
            if (isOwner[_owners[i]]) revert UsdMadOracle__DuplicateOwner();
            else owners.push(_owners[i]);
            isOwner[_owners[i]] = true;
        }
        requiredApprovals = uint256(owners.length / 2) + 1; // Majority approval
        currentEpoch = 0;
    }

    /*//////////////////////////////////////////////////////////////
                Propose, Approve and Execute functions
    //////////////////////////////////////////////////////////////*/


    /*//////////////////////////////////////////////////////////////
                        Price Update Logic
    //////////////////////////////////////////////////////////////*/

    /*
     * The price should be written *1e8, for decimals to be counted!
     */
    function proposePrice(uint256 _price) external onlyOwner {
        if (_price <= 0) revert UsdMadOracle__InvalidPrice();
        priceProposals.push(PriceProposal({price: _price, approvals: 0, epoch: currentEpoch, executed: false}));
        emit PriceProposed(priceProposals.length - 1, _price);
    }

    function approvePrice(uint256 _proposalId) external onlyOwner {
        if (_proposalId >= priceProposals.length) revert UsdMadOracle__InvalidId();

        PriceProposal storage proposal = priceProposals[_proposalId];
        if (proposal.executed) revert UsdMadOracle__AlreadyExecuted();
        if (priceApproved[_proposalId][msg.sender]) revert UsdMadOracle__OwnerHasAlreadyApproved();

        priceApproved[_proposalId][msg.sender] = true;
        proposal.approvals++;

        emit PriceApproved(msg.sender, _proposalId);
    }

    function executePrice(uint256 _proposalId) external onlyOwner {
        if (_proposalId >= priceProposals.length) revert UsdMadOracle__InvalidId();
        PriceProposal storage proposal = priceProposals[_proposalId];
        if (proposal.epoch != currentEpoch) revert UsdMadOracle__EpochChanged(); // Ensure proposal is from the current epoch
        if (proposal.executed) revert UsdMadOracle__AlreadyExecuted();
        if (proposal.approvals < requiredApprovals) revert UsdMadOracle__NotEnoughApprovals();

        price = proposal.price;
        proposal.executed = true;

        emit PriceUpdated(price);
    }

    
    /*//////////////////////////////////////////////////////////////
                        Owner Management Logic
    //////////////////////////////////////////////////////////////*/

    function proposeOwner(address _newOwner) external onlyOwner {
        // Implementation for proposing a new owner

        if (isOwner[_newOwner] || _newOwner == address(0)) revert UsdMadOracle__InvalidOwners();
        ownerProposals.push(OwnerProposal({owner: _newOwner, approvals: 0, epoch: currentEpoch, executed: false}));
        emit OwnerProposed(ownerProposals.length - 1, _newOwner);
    }

    function approveOwner(uint256 _proposalId) external onlyOwner {
        if (_proposalId >= ownerProposals.length) revert UsdMadOracle__InvalidId();
        // Implementation for approving a new owner
        OwnerProposal storage proposal = ownerProposals[_proposalId];
        if (proposal.executed) revert UsdMadOracle__AlreadyExecuted();
        if (ownerApproved[_proposalId][msg.sender]) revert UsdMadOracle__OwnerHasAlreadyApproved();

        ownerApproved[_proposalId][msg.sender] = true;
        proposal.approvals++;

        emit OwnerApproved(msg.sender, _proposalId);
    }

    function executeOwner(uint256 _proposalId) external onlyOwner {
        if (_proposalId >= ownerProposals.length) revert UsdMadOracle__InvalidId();
        // Implementation for executing the addition of a new owner
        OwnerProposal storage proposal = ownerProposals[_proposalId];
        if (proposal.epoch != currentEpoch) revert UsdMadOracle__EpochChanged(); // Ensure proposal is from the current epoch
        if (proposal.executed) revert UsdMadOracle__AlreadyExecuted();
        if (proposal.approvals < requiredApprovals) revert UsdMadOracle__NotEnoughApprovals();

        address newOwner = proposal.owner;
        isOwner[newOwner] = true;
        owners.push(newOwner);
        proposal.executed = true;

        requiredApprovals = uint256(owners.length / 2) + 1; // Update required approvals based on new number of owners
        currentEpoch++; // Increment epoch to invalidate old proposals
        emit OwnerAdded(newOwner);
     }

    /*//////////////////////////////////////////////////////////////
                    Remove Owner Logic
    //////////////////////////////////////////////////////////////*/

    function proposeRemoveOwner(address _ownerToRemove) external onlyOwner {
        if (!isOwner[_ownerToRemove]) revert UsdMadOracle__NotAnOwner();
        if (owners.length <= 1) revert UsdMadOracle__CannotRemoveLastOwner();

        removeOwnerProposals.push(RemoveOwnerProposal({
            ownerToRemove: _ownerToRemove,
            approvals: 0,
            epoch: currentEpoch,
            executed: false
        }));

        emit OwnerRemovalProposed(removeOwnerProposals.length - 1, _ownerToRemove);
    }

    function approveRemoveOwner(uint256 _proposalId) external onlyOwner {
        if (_proposalId >= removeOwnerProposals.length) revert UsdMadOracle__InvalidId();

        RemoveOwnerProposal storage proposal = removeOwnerProposals[_proposalId];
        if (proposal.executed) revert UsdMadOracle__AlreadyExecuted();
        if (removeOwnerApproved[_proposalId][msg.sender]) revert UsdMadOracle__OwnerHasAlreadyApproved();

        removeOwnerApproved[_proposalId][msg.sender] = true;
        proposal.approvals++;

        emit OwnerRemovalApproved(msg.sender, _proposalId);
    }

    function executeRemoveOwner(uint256 _proposalId) external onlyOwner {
        if (_proposalId >= removeOwnerProposals.length) revert UsdMadOracle__InvalidId();

        RemoveOwnerProposal storage proposal = removeOwnerProposals[_proposalId];
        if (proposal.epoch != currentEpoch) revert UsdMadOracle__EpochChanged(); // Ensure proposal is from the current epoch
        if (proposal.executed) revert UsdMadOracle__AlreadyExecuted();
        if (proposal.approvals < requiredApprovals) revert UsdMadOracle__NotEnoughApprovals();
        
        // Double-check at execution time to ensure we don't brick the contract
        if (owners.length <= 1) revert UsdMadOracle__CannotRemoveLastOwner(); 

        address ownerToRemove = proposal.ownerToRemove;

        // Ensure the target is still an owner (in case they were already removed by a competing proposal)
        if (!isOwner[ownerToRemove]) revert UsdMadOracle__NotAnOwner();

        proposal.executed = true;
        isOwner[ownerToRemove] = false;

        // Remove the owner from the owners array using the swap-and-pop technique
        for (uint256 i = 0; i < owners.length; i++) {
            if (owners[i] == ownerToRemove) {
                owners[i] = owners[owners.length - 1]; // Move the last element into the deleted spot
                owners.pop();                          // Remove the last element
                break;
            }
        }

        // Update required approvals based on the new number of owners
        requiredApprovals = uint256(owners.length / 2) + 1; 
        currentEpoch++; // Increment epoch to invalidate old proposals
        emit OwnerRemoved(ownerToRemove);
    }

    /*//////////////////////////////////////////////////////////////
                            Getter functions
    //////////////////////////////////////////////////////////////*/


    
    function getPrice() external view returns (uint256) {
        return price;
    }

    function getPriceProposalsCount() external view returns (uint256) {
        return priceProposals.length;
    }

    function getPriceProposal(uint256 _proposalId) external view returns (PriceProposal memory) {
        if (_proposalId >= priceProposals.length) revert UsdMadOracle__InvalidId();
        return priceProposals[_proposalId];
    }
}
