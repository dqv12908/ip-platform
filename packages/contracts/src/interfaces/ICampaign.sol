// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface ICampaign {
    enum Status {
        Created,
        Approved,
        Rejected,
        Live,
        Ended,
        Finalized
    }

    event FundsCommitted(address indexed investor, uint256 amount);
    event CampaignApproved();
    event CampaignRejected();
    event CampaignFinalized(bool successful, uint256 totalRaised);
    event TokensClaimed(address indexed investor, uint256 tokenAmount);
    event RefundClaimed(address indexed investor, uint256 refundAmount);
    event FundsWithdrawn(address indexed company, uint256 amount);

    function approve() external;
    function reject() external;
    function commit(uint256 amount) external;
    function commitETH() external payable;
    function finalize() external;
    function claimTokens() external;
    function claimRefund() external;
    function withdrawFunds() external;

    function getStatus() external view returns (Status);
    function getAllocation(address investor)
        external
        view
        returns (uint256 accepted, uint256 tokens, uint256 refund);
}
