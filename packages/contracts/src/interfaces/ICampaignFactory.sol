// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface ICampaignFactory {
    event CampaignCreated(
        uint256 indexed campaignId, address campaignAddress, address indexed company
    );

    function createCampaign(
        string calldata name,
        string calldata symbol,
        string calldata metadataURI,
        uint256 minRaise,
        uint256 maxRaise,
        uint256 tokenPrice,
        uint256 startTime,
        uint256 endTime,
        address acceptedAsset
    ) external returns (address);

    function getCampaign(uint256 id) external view returns (address);
    function campaignCount() external view returns (uint256);
    function pause() external;
    function unpause() external;
}
