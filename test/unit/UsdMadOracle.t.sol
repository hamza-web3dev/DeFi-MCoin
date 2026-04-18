// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {Test, console} from "forge-std/Test.sol";
import {UsdMadOracle} from "../../src/Oracle/UsdMadOracle.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {DeployUsdMadOracle} from "../../script/DeployUsdMadOracle.s.sol";

contract UsdMadOracleTest is Test {

    UsdMadOracle oracle;
    DeployUsdMadOracle deployer;
    HelperConfig config;
    address[] owners;
    uint256 deployerKey;

    uint256 public constant NEW_PRICE = 924000000;


    modifier ProposePrice(uint256 _price) {
        vm.startPrank(owners[0]);
        oracle.proposePrice(_price);
        vm.stopPrank();
        _;
    }

    modifier ApprovePrice(uint256 _ownerId, uint256 _proposalId) {
        vm.startPrank(owners[_ownerId]);
        oracle.approvePrice(_proposalId);
        vm.stopPrank();
        _;
    }

    modifier ProposeOwner(address _newOwner) {
        vm.startPrank(owners[0]);
        oracle.proposeOwner(_newOwner);
        vm.stopPrank();
        _;
    }

    modifier ApproveOwner(uint256 _ownerId, uint256 _proposalId) {
        vm.startPrank(owners[_ownerId]);
        oracle.approveOwner(_proposalId);
        vm.stopPrank();
        _;
    }

    modifier ProposeRemoveOwner(address _ownerToRemove) {
        vm.startPrank(owners[0]);
        oracle.proposeRemoveOwner(_ownerToRemove);
        vm.stopPrank();
        _;
    }

    modifier ApproveRemoveOwner(uint256 _ownerId, uint256 _proposalId) {
        vm.startPrank(owners[_ownerId]);
        oracle.approveRemoveOwner(_proposalId);
        vm.stopPrank();
        _;
    }

    modifier RemoveOwner(address _owner) {
        vm.startPrank(owners[0]);
        oracle.proposeRemoveOwner(_owner);
        oracle.approveRemoveOwner(0);
        vm.stopPrank();

        vm.startPrank(owners[1]);
        oracle.approveRemoveOwner(0);
        oracle.executeRemoveOwner(0);
        vm.stopPrank();
        _;
    }

    function setUp() public {
        deployer = new DeployUsdMadOracle();
        (oracle, config) = deployer.run();

        owners = config.getOwners();
        deployerKey = config.getDeployerKey();
    }

    function testPrice() public view {
        uint256 expectedPrice = 922000000; // 9.22 * 1e8
        uint256 actualPrice = oracle.getPrice();
        assertEq(expectedPrice, actualPrice, "The price should be 9.22 USD with 8 decimals");
    }

    function testProposePrice() public {
        vm.startPrank(owners[1]);
        oracle.proposePrice(NEW_PRICE);

        UsdMadOracle.PriceProposal memory proposal = oracle.getPriceProposal(1);
        assertEq(proposal.price, NEW_PRICE, "Proposed price should match the new price");
        assertEq(proposal.approvals, 0, "Initial approvals should be 0");
        assertEq(proposal.executed, false, "Proposal should not be executed yet");
        vm.stopPrank();

        uint256 actualPrice = oracle.getPrice();
        assertEq(actualPrice, 922000000, "The price should be updated to the new price after execution");
    }

    function testProposePriceRevertsIfZero() public {
        vm.startPrank(owners[1]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidPrice.selector);
        oracle.proposePrice(0);
        vm.stopPrank();
    }

    function testProposePriceRevertsIfNotOwner() public {
        vm.startPrank(address(0x123));
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotOwner.selector);
        oracle.proposePrice(NEW_PRICE);
        vm.stopPrank();
    }

    function testApprovePrice() public ProposePrice(NEW_PRICE) {
        vm.startPrank(owners[1]);
        oracle.approvePrice(1);

        UsdMadOracle.PriceProposal memory proposal = oracle.getPriceProposal(1);
        assertEq(proposal.approvals, 1, "Approvals should be 1 after one approval");
        assertEq(proposal.executed, false, "Proposal should not be executed yet");
        vm.stopPrank();
    }

    function testApprovePriceRevertsIfNotOwner() public ProposePrice(NEW_PRICE) {
        vm.startPrank(address(0x123));
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotOwner.selector);
        oracle.approvePrice(1);
        vm.stopPrank();
    }

    function testApprovePriceRevertsIfInvalidId() public ProposePrice(NEW_PRICE) {
        vm.startPrank(owners[1]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidId.selector);
        oracle.approvePrice(999);
        vm.stopPrank();
    }

    function testExecutePriceRevertsIfNotEnoughApprovals() public ProposePrice(NEW_PRICE) ApprovePrice(0, 1) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotEnoughApprovals.selector);
        oracle.executePrice(1);
        vm.stopPrank();
    }

    function testExecutePriceRevertsIfInvalidId() public ProposePrice(NEW_PRICE) ApprovePrice(0, 1) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidId.selector);
        oracle.executePrice(999);
        vm.stopPrank();
    }

    function testExecutePriceRevertsIfAnOwnerIsRemovedAfterApproval() public ProposePrice(NEW_PRICE) ApprovePrice(0, 1) ApprovePrice(1, 1) RemoveOwner(owners[1]) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__EpochChanged.selector);
        oracle.executePrice(1);
        vm.stopPrank();
    }

    function testExecutePrice() public ProposePrice(NEW_PRICE) ApprovePrice(0, 1) ApprovePrice(1, 1) {
        vm.startPrank(owners[0]);
        oracle.executePrice(1);
        vm.stopPrank();

        uint256 actualPrice = oracle.getPrice();
        assertEq(actualPrice, NEW_PRICE, "The price should be updated to the new price after execution");
    }

    function testExecutePriceRevertsIfAlreadyExecuted() public {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__AlreadyExecuted.selector);
        oracle.executePrice(0);
        vm.stopPrank();
    }

    function testProposeOwner() public {
        address newOwner = address(0x123);

        vm.startPrank(owners[0]);
        oracle.proposeOwner(newOwner);
        vm.stopPrank();

        (address owner, uint256 approvals, uint256 epoch, bool executed) = oracle.ownerProposals(0);
        assertEq(owner, newOwner, "Proposed owner should match the submitted address");
        assertEq(approvals, 0, "New owner proposal should start with zero approvals");
        assertEq(epoch, 0, "New owner proposal should use the current epoch");
        assertFalse(executed, "New owner proposal should not be executed immediately");
        assertFalse(oracle.isOwner(newOwner), "New owner should not be active until executed");
    }

    function testProposeOwnerRevertsIfNotOwner() public {
        vm.startPrank(address(0xabc));
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotOwner.selector);
        oracle.proposeOwner(address(0x123));
        vm.stopPrank();
    }

    function testApproveOwner() public ProposeOwner(address(0x123)) {
        vm.startPrank(owners[1]);
        oracle.approveOwner(0);
        vm.stopPrank();

        (, uint256 approvals, uint256 epoch, bool executed) = oracle.ownerProposals(0);
        assertEq(approvals, 1, "Approvals should increment after an owner approves");
        assertEq(epoch, 0, "The owner proposal should remain at epoch zero before execution");
        assertFalse(executed, "The owner proposal should not execute when only approved");
    }

    function testApproveOwnerRevertsIfNotOwner() public ProposeOwner(address(0x123)) {
        vm.startPrank(address(0xabc));
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotOwner.selector);
        oracle.approveOwner(0);
        vm.stopPrank();
    }

    function testApproveOwnerRevertsIfInvalidId() public ProposeOwner(address(0x123)) {
        vm.startPrank(owners[1]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidId.selector);
        oracle.approveOwner(999);
        vm.stopPrank();
    }

    function testExecuteOwnerRevertsIfInvalidId() public ProposeOwner(address(0x123)) ApproveOwner(0, 0) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidId.selector);
        oracle.executeOwner(999);
        vm.stopPrank();
    }

    function testProposeOwnerRevertsIfDuplicateOwner() public {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidOwners.selector);
        oracle.proposeOwner(owners[1]);
        vm.stopPrank();
    }

    function testExecuteOwner() public ProposeOwner(address(0x123)) ApproveOwner(0, 0) ApproveOwner(1, 0) {
        vm.startPrank(owners[0]);
        oracle.executeOwner(0);
        vm.stopPrank();

        assertTrue(oracle.isOwner(address(0x123)), "The new owner should be active after execution");
        assertEq(oracle.requiredApprovals(), 3, "Required approvals should update after adding a new owner");
        assertEq(oracle.currentEpoch(), 1, "A successful owner add should increment the epoch");
    }

    function testExecuteOwnerRevertsIfNotEnoughApprovals() public ProposeOwner(address(0x123)) ApproveOwner(0, 0) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotEnoughApprovals.selector);
        oracle.executeOwner(0);
        vm.stopPrank();
    }

    function testProposeRemoveOwner() public {
        vm.startPrank(owners[0]);
        oracle.proposeRemoveOwner(owners[1]);
        vm.stopPrank();

        (address ownerToRemove, uint64 approvals, uint256 epoch, bool executed) = oracle.removeOwnerProposals(0);
        assertEq(ownerToRemove, owners[1], "Proposed removal target should match the owner passed");
        assertEq(approvals, 0, "Remove owner proposal should start with zero approvals");
        assertEq(epoch, 0, "Remove owner proposal should use the current epoch");
        assertFalse(executed, "Remove owner proposal should not be executed immediately");
    }

    function testProposeRemoveOwnerRevertsIfNotOwner() public {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotAnOwner.selector);
        oracle.proposeRemoveOwner(address(0x123));
        vm.stopPrank();
    }

    function testApproveRemoveOwnerRevertsIfNotOwner() public ProposeRemoveOwner(owners[1]) {
        vm.startPrank(address(0xabc));
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotOwner.selector);
        oracle.approveRemoveOwner(0);
        vm.stopPrank();
    }

    function testApproveRemoveOwnerRevertsIfInvalidId() public {
        vm.startPrank(owners[1]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidId.selector);
        oracle.approveRemoveOwner(999);
        vm.stopPrank();
    }

    function testExecuteRemoveOwnerRevertsIfInvalidId() public ProposeRemoveOwner(owners[1]) ApproveRemoveOwner(0, 0) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__InvalidId.selector);
        oracle.executeRemoveOwner(999);
        vm.stopPrank();
    }

    function testExecuteRemoveOwner() public ProposeRemoveOwner(owners[1]) ApproveRemoveOwner(0, 0) ApproveRemoveOwner(2, 0) {
        vm.startPrank(owners[0]);
        oracle.executeRemoveOwner(0);
        vm.stopPrank();

        assertFalse(oracle.isOwner(owners[1]), "Removed owner should no longer be active");
        assertEq(oracle.requiredApprovals(), 2, "Required approvals should update after removing an owner");
        assertEq(oracle.currentEpoch(), 1, "A successful owner removal should increment the epoch");
    }

    function testExecuteRemoveOwnerRevertsIfNotEnoughApprovals() public ProposeRemoveOwner(owners[1]) ApproveRemoveOwner(0, 0) {
        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__NotEnoughApprovals.selector);
        oracle.executeRemoveOwner(0);
        vm.stopPrank();
    }

    function testProposeRemoveOwnerRevertsIfLastOwner() public {
        address[] memory singleOwner = new address[](1);
        singleOwner[0] = owners[0];
        UsdMadOracle soloOracle = new UsdMadOracle(singleOwner);

        vm.startPrank(owners[0]);
        vm.expectRevert(UsdMadOracle.UsdMadOracle__CannotRemoveLastOwner.selector);
        soloOracle.proposeRemoveOwner(owners[0]);
        vm.stopPrank();
    }

}
