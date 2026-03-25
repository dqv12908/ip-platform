// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {ICampaign} from "./interfaces/ICampaign.sol";
import {IPToken} from "./IPToken.sol";

/// @title Campaign
/// @notice Manages a single IP-backed fundraising campaign with commit, finalize,
///         pro-rata allocation, token claim, and refund logic.
contract Campaign is ICampaign, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // --- Immutables ---
    address public immutable factory;
    address public immutable company;
    string public name;
    string public symbol;
    string public metadataURI;
    uint256 public immutable minRaise;
    uint256 public immutable maxRaise;
    uint256 public immutable tokenPrice;
    uint256 public immutable startTime;
    uint256 public immutable endTime;
    address public immutable acceptedAsset; // address(0) = ETH

    // --- State ---
    bool public approved;
    bool public rejected;
    bool public finalized;
    bool public successful;
    uint256 public totalCommitted;

    mapping(address => uint256) public commitments;
    mapping(address => bool) public tokensClaimed;
    mapping(address => bool) public refundClaimed;
    bool public fundsWithdrawn;

    IPToken public token;

    // --- Modifiers ---
    modifier onlyFactory() {
        require(msg.sender == factory, "Campaign: caller is not factory");
        _;
    }

    modifier whenNotPaused() {
        // Read pause state from factory
        (bool success, bytes memory data) =
            factory.staticcall(abi.encodeWithSignature("paused()"));
        require(success && !abi.decode(data, (bool)), "Campaign: factory is paused");
        _;
    }

    constructor(
        address factory_,
        address company_,
        string memory name_,
        string memory symbol_,
        string memory metadataURI_,
        uint256 minRaise_,
        uint256 maxRaise_,
        uint256 tokenPrice_,
        uint256 startTime_,
        uint256 endTime_,
        address acceptedAsset_
    ) {
        require(company_ != address(0), "Campaign: zero company");
        require(minRaise_ > 0, "Campaign: zero min raise");
        require(maxRaise_ >= minRaise_, "Campaign: max < min");
        require(tokenPrice_ > 0, "Campaign: zero token price");
        require(startTime_ > block.timestamp, "Campaign: start in past");
        require(endTime_ > startTime_, "Campaign: end <= start");

        factory = factory_;
        company = company_;
        name = name_;
        symbol = symbol_;
        metadataURI = metadataURI_;
        minRaise = minRaise_;
        maxRaise = maxRaise_;
        tokenPrice = tokenPrice_;
        startTime = startTime_;
        endTime = endTime_;
        acceptedAsset = acceptedAsset_;
    }

    // --- Admin actions (called via factory) ---

    function approve() external onlyFactory {
        require(!approved && !rejected, "Campaign: already decided");
        approved = true;
        emit CampaignApproved();
    }

    function reject() external onlyFactory {
        require(!approved && !rejected, "Campaign: already decided");
        rejected = true;
        emit CampaignRejected();
    }

    // --- Investor actions ---

    function commitETH() external payable nonReentrant whenNotPaused {
        require(acceptedAsset == address(0), "Campaign: ETH not accepted");
        require(msg.value > 0, "Campaign: zero amount");
        _commit(msg.sender, msg.value);
    }

    function commit(uint256 amount) external nonReentrant whenNotPaused {
        require(acceptedAsset != address(0), "Campaign: use commitETH");
        require(amount > 0, "Campaign: zero amount");
        IERC20(acceptedAsset).safeTransferFrom(msg.sender, address(this), amount);
        _commit(msg.sender, amount);
    }

    function _commit(address investor, uint256 amount) internal {
        Status status = getStatus();
        require(status == Status.Live, "Campaign: not live");

        commitments[investor] += amount;
        totalCommitted += amount;
        emit FundsCommitted(investor, amount);
    }

    // --- Finalization ---

    function finalize() external nonReentrant whenNotPaused {
        require(getStatus() == Status.Ended, "Campaign: not ended");
        require(!finalized, "Campaign: already finalized");

        finalized = true;
        successful = totalCommitted >= minRaise;

        if (successful) {
            // Calculate total token supply based on accepted funds
            uint256 acceptedFunds = totalCommitted > maxRaise ? maxRaise : totalCommitted;
            uint256 totalTokens = (acceptedFunds * 1e18) / tokenPrice;

            // Deploy token and mint entire supply to this contract
            token = new IPToken(name, symbol, address(this), totalTokens);
        }

        emit CampaignFinalized(successful, totalCommitted);
    }

    // --- Claims ---

    function claimTokens() external nonReentrant whenNotPaused {
        require(finalized && successful, "Campaign: not finalized successful");
        require(commitments[msg.sender] > 0, "Campaign: no commitment");
        require(!tokensClaimed[msg.sender], "Campaign: already claimed tokens");

        tokensClaimed[msg.sender] = true;

        (, uint256 tokens,) = getAllocation(msg.sender);
        require(tokens > 0, "Campaign: zero allocation");

        IERC20(address(token)).safeTransfer(msg.sender, tokens);
        emit TokensClaimed(msg.sender, tokens);
    }

    function claimRefund() external nonReentrant whenNotPaused {
        require(finalized, "Campaign: not finalized");
        require(commitments[msg.sender] > 0, "Campaign: no commitment");
        require(!refundClaimed[msg.sender], "Campaign: already claimed refund");

        (,, uint256 refund) = getAllocation(msg.sender);
        require(refund > 0, "Campaign: no refund");

        refundClaimed[msg.sender] = true;

        _transferOut(msg.sender, refund);
        emit RefundClaimed(msg.sender, refund);
    }

    // --- Company withdrawal ---

    function withdrawFunds() external nonReentrant whenNotPaused {
        require(msg.sender == company, "Campaign: not company");
        require(finalized && successful, "Campaign: not finalized successful");
        require(!fundsWithdrawn, "Campaign: already withdrawn");

        fundsWithdrawn = true;

        uint256 acceptedFunds = totalCommitted > maxRaise ? maxRaise : totalCommitted;
        _transferOut(company, acceptedFunds);
        emit FundsWithdrawn(company, acceptedFunds);
    }

    // --- View functions ---

    function getStatus() public view returns (Status) {
        if (rejected) return Status.Rejected;
        if (finalized) return Status.Finalized;
        if (!approved) return Status.Created;
        if (block.timestamp < startTime) return Status.Approved;
        if (block.timestamp < endTime) return Status.Live;
        return Status.Ended;
    }

    function getAllocation(address investor)
        public
        view
        returns (uint256 accepted, uint256 tokens, uint256 refund)
    {
        uint256 committed = commitments[investor];
        if (committed == 0) return (0, 0, 0);

        if (!finalized) {
            // Before finalization, show estimates
            if (totalCommitted > maxRaise) {
                accepted = (committed * maxRaise) / totalCommitted;
            } else {
                accepted = committed;
            }
            tokens = (accepted * 1e18) / tokenPrice;
            refund = committed - accepted;
            return (accepted, tokens, refund);
        }

        if (!successful) {
            // Failed campaign: full refund
            return (0, 0, committed);
        }

        // Successful campaign
        if (totalCommitted > maxRaise) {
            // Oversubscribed: pro-rata
            accepted = (committed * maxRaise) / totalCommitted;
        } else {
            accepted = committed;
        }
        tokens = (accepted * 1e18) / tokenPrice;
        refund = committed - accepted;
    }

    // --- Internal ---

    function _transferOut(address to, uint256 amount) internal {
        if (acceptedAsset == address(0)) {
            (bool sent,) = to.call{value: amount}("");
            require(sent, "Campaign: ETH transfer failed");
        } else {
            IERC20(acceptedAsset).safeTransfer(to, amount);
        }
    }
}
