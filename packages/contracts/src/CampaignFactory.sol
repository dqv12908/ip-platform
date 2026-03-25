// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ICampaignFactory} from "./interfaces/ICampaignFactory.sol";
import {Campaign} from "./Campaign.sol";

/// @title CampaignFactory
/// @notice Deploys and manages Campaign instances. Controls admin roles and emergency pause.
contract CampaignFactory is ICampaignFactory, AccessControl, Pausable {
    bytes32 public constant CAMPAIGN_ADMIN_ROLE = keccak256("CAMPAIGN_ADMIN_ROLE");

    address[] public campaigns;

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(CAMPAIGN_ADMIN_ROLE, admin);
    }

    function createCampaign(
        string calldata name_,
        string calldata symbol_,
        string calldata metadataURI_,
        uint256 minRaise_,
        uint256 maxRaise_,
        uint256 tokenPrice_,
        uint256 startTime_,
        uint256 endTime_,
        address acceptedAsset_
    ) external whenNotPaused returns (address) {
        Campaign campaign = new Campaign(
            address(this),
            msg.sender,
            name_,
            symbol_,
            metadataURI_,
            minRaise_,
            maxRaise_,
            tokenPrice_,
            startTime_,
            endTime_,
            acceptedAsset_
        );

        uint256 id = campaigns.length;
        campaigns.push(address(campaign));

        emit CampaignCreated(id, address(campaign), msg.sender);
        return address(campaign);
    }

    function approveCampaign(uint256 id) external onlyRole(CAMPAIGN_ADMIN_ROLE) {
        Campaign(campaigns[id]).approve();
    }

    function rejectCampaign(uint256 id) external onlyRole(CAMPAIGN_ADMIN_ROLE) {
        Campaign(campaigns[id]).reject();
    }

    function getCampaign(uint256 id) external view returns (address) {
        return campaigns[id];
    }

    function campaignCount() external view returns (uint256) {
        return campaigns.length;
    }

    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }
}
