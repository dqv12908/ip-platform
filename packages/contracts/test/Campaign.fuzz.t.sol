// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {CampaignFactory} from "../src/CampaignFactory.sol";
import {Campaign} from "../src/Campaign.sol";
import {ICampaign} from "../src/interfaces/ICampaign.sol";

contract CampaignFuzzTest is Test {
    CampaignFactory factory;
    address admin = makeAddr("admin");
    address company = makeAddr("company");

    function setUp() public {
        factory = new CampaignFactory(admin);
    }

    /// @notice Fuzz: pro-rata allocations should never exceed maxRaise in total
    function testFuzz_proRataAllocationsNeverExceedMax(
        uint256 commit1,
        uint256 commit2,
        uint256 commit3
    ) public {
        // Bound to reasonable ranges
        commit1 = bound(commit1, 1 ether, 500 ether);
        commit2 = bound(commit2, 1 ether, 500 ether);
        commit3 = bound(commit3, 1 ether, 500 ether);

        uint256 maxRaise = 100 ether;
        uint256 minRaise = 10 ether;
        uint256 tokenPrice = 0.01 ether;
        uint256 start = block.timestamp + 1 hours;
        uint256 end = block.timestamp + 7 days;

        vm.prank(company);
        address addr = factory.createCampaign(
            "Fuzz", "FZ", "", minRaise, maxRaise, tokenPrice, start, end, address(0)
        );
        Campaign c = Campaign(payable(addr));

        vm.prank(admin);
        factory.approveCampaign(0);

        vm.warp(start);

        address inv1 = makeAddr("inv1");
        address inv2 = makeAddr("inv2");
        address inv3 = makeAddr("inv3");
        vm.deal(inv1, commit1);
        vm.deal(inv2, commit2);
        vm.deal(inv3, commit3);

        vm.prank(inv1);
        c.commitETH{value: commit1}();
        vm.prank(inv2);
        c.commitETH{value: commit2}();
        vm.prank(inv3);
        c.commitETH{value: commit3}();

        vm.warp(end);
        c.finalize();

        if (c.successful()) {
            (uint256 accepted1,,) = c.getAllocation(inv1);
            (uint256 accepted2,,) = c.getAllocation(inv2);
            (uint256 accepted3,,) = c.getAllocation(inv3);

            uint256 totalAccepted = accepted1 + accepted2 + accepted3;

            // Total accepted should never exceed maxRaise
            assertLe(totalAccepted, maxRaise, "total accepted > maxRaise");

            // Each investor's refund + accepted should equal their commitment
            (,, uint256 refund1) = c.getAllocation(inv1);
            (,, uint256 refund2) = c.getAllocation(inv2);
            (,, uint256 refund3) = c.getAllocation(inv3);

            assertEq(accepted1 + refund1, commit1, "inv1 sum mismatch");
            assertEq(accepted2 + refund2, commit2, "inv2 sum mismatch");
            assertEq(accepted3 + refund3, commit3, "inv3 sum mismatch");
        }
    }

    /// @notice Fuzz: single investor commit amount, verify token math
    function testFuzz_tokenAllocationMath(uint256 commitAmount) public {
        commitAmount = bound(commitAmount, 10 ether, 1000 ether);

        uint256 maxRaise = 1000 ether;
        uint256 minRaise = 1 ether;
        uint256 tokenPrice = 0.05 ether;
        uint256 start = block.timestamp + 1 hours;
        uint256 end = block.timestamp + 7 days;

        vm.prank(company);
        address addr = factory.createCampaign(
            "Fuzz2", "FZ2", "", minRaise, maxRaise, tokenPrice, start, end, address(0)
        );
        Campaign c = Campaign(payable(addr));

        vm.prank(admin);
        factory.approveCampaign(0);

        vm.warp(start);

        address inv = makeAddr("investor");
        vm.deal(inv, commitAmount);

        vm.prank(inv);
        c.commitETH{value: commitAmount}();

        vm.warp(end);
        c.finalize();

        assertTrue(c.successful());

        (uint256 accepted, uint256 tokens, uint256 refund) = c.getAllocation(inv);

        // Not oversubscribed: full amount accepted
        assertEq(accepted, commitAmount);
        assertEq(refund, 0);

        // Token math: accepted * 1e18 / tokenPrice
        uint256 expectedTokens = (commitAmount * 1e18) / tokenPrice;
        assertEq(tokens, expectedTokens);
    }
}
