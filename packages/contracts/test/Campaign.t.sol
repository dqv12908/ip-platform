// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {CampaignFactory} from "../src/CampaignFactory.sol";
import {Campaign} from "../src/Campaign.sol";
import {ICampaign} from "../src/interfaces/ICampaign.sol";

contract CampaignTest is Test {
    CampaignFactory factory;
    address admin = makeAddr("admin");
    address company = makeAddr("company");
    address investor1 = makeAddr("investor1");
    address investor2 = makeAddr("investor2");

    uint256 constant MIN_RAISE = 10 ether;
    uint256 constant MAX_RAISE = 100 ether;
    uint256 constant TOKEN_PRICE = 0.01 ether; // 1 token = 0.01 ETH
    uint256 startTime;
    uint256 endTime;

    function setUp() public {
        factory = new CampaignFactory(admin);
        startTime = block.timestamp + 1 hours;
        endTime = block.timestamp + 7 days;

        // Fund investors
        vm.deal(investor1, 200 ether);
        vm.deal(investor2, 200 ether);
    }

    function _createAndApproveCampaign() internal returns (Campaign) {
        vm.prank(company);
        address addr = factory.createCampaign(
            "Test IP Token",
            "TIPT",
            "ipfs://metadata",
            MIN_RAISE,
            MAX_RAISE,
            TOKEN_PRICE,
            startTime,
            endTime,
            address(0) // ETH
        );
        Campaign campaign = Campaign(payable(addr));

        vm.prank(admin);
        factory.approveCampaign(0);

        return campaign;
    }

    // --- Creation tests ---

    function test_createCampaign() public {
        vm.prank(company);
        address addr = factory.createCampaign(
            "Test IP Token",
            "TIPT",
            "ipfs://metadata",
            MIN_RAISE,
            MAX_RAISE,
            TOKEN_PRICE,
            startTime,
            endTime,
            address(0)
        );
        assertEq(factory.campaignCount(), 1);
        assertEq(factory.getCampaign(0), addr);

        Campaign c = Campaign(payable(addr));
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Created));
    }

    function test_approveCampaign() public {
        Campaign c = _createAndApproveCampaign();
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Approved));
    }

    function test_rejectCampaign() public {
        vm.prank(company);
        factory.createCampaign(
            "Test", "T", "", MIN_RAISE, MAX_RAISE, TOKEN_PRICE, startTime, endTime, address(0)
        );

        vm.prank(admin);
        factory.rejectCampaign(0);

        Campaign c = Campaign(payable(factory.getCampaign(0)));
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Rejected));
    }

    // --- Commit tests ---

    function test_commitETH() public {
        Campaign c = _createAndApproveCampaign();

        // Advance to live period
        vm.warp(startTime);

        vm.prank(investor1);
        c.commitETH{value: 50 ether}();

        assertEq(c.commitments(investor1), 50 ether);
        assertEq(c.totalCommitted(), 50 ether);
    }

    function test_revert_commitBeforeLive() public {
        Campaign c = _createAndApproveCampaign();

        vm.prank(investor1);
        vm.expectRevert("Campaign: not live");
        c.commitETH{value: 1 ether}();
    }

    // --- Finalization: success ---

    function test_finalizeSuccess() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        vm.prank(investor1);
        c.commitETH{value: 50 ether}();

        vm.warp(endTime);
        c.finalize();

        assertTrue(c.finalized());
        assertTrue(c.successful());
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Finalized));
        assertTrue(address(c.token()) != address(0));
    }

    // --- Finalization: failure ---

    function test_finalizeFail() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        vm.prank(investor1);
        c.commitETH{value: 5 ether}(); // Below MIN_RAISE

        vm.warp(endTime);
        c.finalize();

        assertTrue(c.finalized());
        assertFalse(c.successful());
    }

    // --- Claim tokens (no oversubscription) ---

    function test_claimTokens() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        vm.prank(investor1);
        c.commitETH{value: 50 ether}();

        vm.warp(endTime);
        c.finalize();

        vm.prank(investor1);
        c.claimTokens();

        // 50 ETH / 0.01 ETH per token = 5000 tokens (in 1e18 units)
        uint256 expectedTokens = (50 ether * 1e18) / TOKEN_PRICE;
        assertEq(c.token().balanceOf(investor1), expectedTokens);
    }

    // --- Refund on failure ---

    function test_refundOnFailure() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        vm.prank(investor1);
        c.commitETH{value: 5 ether}();

        uint256 balBefore = investor1.balance;

        vm.warp(endTime);
        c.finalize();

        vm.prank(investor1);
        c.claimRefund();

        assertEq(investor1.balance, balBefore + 5 ether);
    }

    // --- Oversubscription: pro-rata ---

    function test_oversubscription() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        // Commit 150 ETH total (max is 100 ETH)
        vm.prank(investor1);
        c.commitETH{value: 100 ether}();
        vm.prank(investor2);
        c.commitETH{value: 50 ether}();

        vm.warp(endTime);
        c.finalize();

        // Investor1: 100/150 * 100 = 66.666... ETH accepted
        (uint256 accepted1, uint256 tokens1, uint256 refund1) = c.getAllocation(investor1);
        assertEq(accepted1, (100 ether * MAX_RAISE) / 150 ether);
        assertGt(tokens1, 0);
        assertEq(refund1, 100 ether - accepted1);

        // Investor2: 50/150 * 100 = 33.333... ETH accepted
        (uint256 accepted2,, uint256 refund2) = c.getAllocation(investor2);
        assertEq(accepted2, (50 ether * MAX_RAISE) / 150 ether);
        assertEq(refund2, 50 ether - accepted2);

        // Claim tokens and refunds
        uint256 bal1Before = investor1.balance;
        vm.prank(investor1);
        c.claimTokens();
        vm.prank(investor1);
        c.claimRefund();
        assertEq(investor1.balance, bal1Before + refund1);
        assertEq(c.token().balanceOf(investor1), tokens1);
    }

    // --- Company withdrawal ---

    function test_companyWithdraw() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        vm.prank(investor1);
        c.commitETH{value: 50 ether}();

        vm.warp(endTime);
        c.finalize();

        uint256 balBefore = company.balance;
        vm.prank(company);
        c.withdrawFunds();

        assertEq(company.balance, balBefore + 50 ether);
    }

    // --- Emergency pause ---

    function test_pauseBlocksCommit() public {
        Campaign c = _createAndApproveCampaign();
        vm.warp(startTime);

        vm.prank(admin);
        factory.pause();

        vm.prank(investor1);
        vm.expectRevert("Campaign: factory is paused");
        c.commitETH{value: 1 ether}();
    }
}
