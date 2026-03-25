// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {CampaignFactory} from "../src/CampaignFactory.sol";
import {Campaign} from "../src/Campaign.sol";
import {ICampaign} from "../src/interfaces/ICampaign.sol";

contract CampaignEdgeTest is Test {
    CampaignFactory factory;
    address admin = makeAddr("admin");
    address company = makeAddr("company");
    address investor = makeAddr("investor");

    uint256 constant MIN_RAISE = 10 ether;
    uint256 constant MAX_RAISE = 100 ether;
    uint256 constant TOKEN_PRICE = 0.01 ether;
    uint256 startTime;
    uint256 endTime;

    function setUp() public {
        factory = new CampaignFactory(admin);
        startTime = block.timestamp + 1 hours;
        endTime = block.timestamp + 7 days;
        vm.deal(investor, 1000 ether);
    }

    function _createApprovedCampaign() internal returns (Campaign) {
        vm.prank(company);
        address addr = factory.createCampaign(
            "Edge", "EDG", "", MIN_RAISE, MAX_RAISE, TOKEN_PRICE, startTime, endTime, address(0)
        );
        vm.prank(admin);
        factory.approveCampaign(0);
        return Campaign(payable(addr));
    }

    // --- Double-claim prevention ---

    function test_revert_doubleClaimTokens() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 50 ether}();
        vm.warp(endTime);
        c.finalize();

        vm.prank(investor);
        c.claimTokens();

        vm.prank(investor);
        vm.expectRevert("Campaign: already claimed tokens");
        c.claimTokens();
    }

    function test_revert_doubleClaimRefund() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 5 ether}(); // Below min
        vm.warp(endTime);
        c.finalize();

        vm.prank(investor);
        c.claimRefund();

        vm.prank(investor);
        vm.expectRevert("Campaign: already claimed refund");
        c.claimRefund();
    }

    // --- Access control ---

    function test_revert_nonCompanyWithdraw() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 50 ether}();
        vm.warp(endTime);
        c.finalize();

        vm.prank(investor);
        vm.expectRevert("Campaign: not company");
        c.withdrawFunds();
    }

    function test_revert_doubleWithdraw() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 50 ether}();
        vm.warp(endTime);
        c.finalize();

        vm.prank(company);
        c.withdrawFunds();

        vm.prank(company);
        vm.expectRevert("Campaign: already withdrawn");
        c.withdrawFunds();
    }

    function test_revert_nonAdminApprove() public {
        vm.prank(company);
        factory.createCampaign(
            "X", "X", "", MIN_RAISE, MAX_RAISE, TOKEN_PRICE, startTime, endTime, address(0)
        );

        vm.prank(investor);
        vm.expectRevert();
        factory.approveCampaign(0);
    }

    // --- State transition guards ---

    function test_revert_commitAfterEnd() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(endTime); // Skip past end

        vm.prank(investor);
        vm.expectRevert("Campaign: not live");
        c.commitETH{value: 1 ether}();
    }

    function test_revert_finalizeBeforeEnd() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);

        vm.expectRevert("Campaign: not ended");
        c.finalize();
    }

    function test_revert_doubleFinalize() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 50 ether}();
        vm.warp(endTime);
        c.finalize();

        vm.expectRevert("Campaign: not ended");
        c.finalize();
    }

    function test_revert_claimTokensOnFailedCampaign() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 5 ether}();
        vm.warp(endTime);
        c.finalize();

        vm.prank(investor);
        vm.expectRevert("Campaign: not finalized successful");
        c.claimTokens();
    }

    function test_revert_claimRefundBeforeFinalize() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);
        vm.prank(investor);
        c.commitETH{value: 5 ether}();
        vm.warp(endTime);

        vm.prank(investor);
        vm.expectRevert("Campaign: not finalized");
        c.claimRefund();
    }

    // --- Zero commitment guard ---

    function test_revert_zeroCommit() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);

        vm.prank(investor);
        vm.expectRevert("Campaign: zero amount");
        c.commitETH{value: 0}();
    }

    // --- Commit at exact boundaries ---

    function test_commitAtExactStartTime() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime); // Exactly at start

        vm.prank(investor);
        c.commitETH{value: 1 ether}();
        assertEq(c.commitments(investor), 1 ether);
    }

    function test_revert_commitAtExactEndTime() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(endTime); // Exactly at end — should be Ended status

        vm.prank(investor);
        vm.expectRevert("Campaign: not live");
        c.commitETH{value: 1 ether}();
    }

    // --- Lifecycle status transitions ---

    function test_statusTransitions() public {
        vm.prank(company);
        address addr = factory.createCampaign(
            "Status", "ST", "", MIN_RAISE, MAX_RAISE, TOKEN_PRICE, startTime, endTime, address(0)
        );
        Campaign c = Campaign(payable(addr));

        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Created));

        vm.prank(admin);
        factory.approveCampaign(0);
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Approved));

        vm.warp(startTime);
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Live));

        vm.warp(endTime);
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Ended));

        c.finalize();
        assertEq(uint256(c.getStatus()), uint256(ICampaign.Status.Finalized));
    }

    // --- Exact min raise boundary ---

    function test_exactMinRaiseSucceeds() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);

        vm.prank(investor);
        c.commitETH{value: MIN_RAISE}(); // Exactly min

        vm.warp(endTime);
        c.finalize();

        assertTrue(c.successful());
    }

    function test_belowMinRaiseFails() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);

        vm.prank(investor);
        c.commitETH{value: MIN_RAISE - 1}(); // 1 wei below min

        vm.warp(endTime);
        c.finalize();

        assertFalse(c.successful());
    }

    // --- No refund when not oversubscribed and successful ---

    function test_noRefundWhenNotOversubscribed() public {
        Campaign c = _createApprovedCampaign();
        vm.warp(startTime);

        vm.prank(investor);
        c.commitETH{value: 50 ether}();

        vm.warp(endTime);
        c.finalize();

        (,, uint256 refund) = c.getAllocation(investor);
        assertEq(refund, 0);

        vm.prank(investor);
        vm.expectRevert("Campaign: no refund");
        c.claimRefund();
    }
}
