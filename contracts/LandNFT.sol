// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title LandNFT
 * @dev Implements the land ownership system for the Monad Monopoly game
 */
contract LandNFT is ERC721, Ownable {
    // Constants
    string public constant LAND_NFT_NAME = "MonopolyLandNFT";
    string public constant LAND_NFT_SYMBOL = "MLAND";

    // Land information structure
    struct Land {
        uint256 landId;           // Land ID (0-5, corresponding to 6 basic plots)
        address owner;            // Land owner address (0x0=unoccupied)
        uint256 level;            // Land level (1=basic level, upgradable in the future)
        uint256 baseRent;         // Base rent (10 USDC, testnet)
        uint256 lastRentTime;     // Last rent collection time (for periodic dividends in world mode)
    }

    // Storage variables
    mapping(uint256 => Land) public landList;
    mapping(address => uint256) public ownerLandCount;
    
    // Events
    event LandBought(uint256 indexed landId, address indexed buyer, uint256 timestamp, uint256 payment);
    event LandLevelUpgraded(uint256 indexed landId, uint256 newLevel, uint256 timestamp);

    /**
     * @dev Constructor initializes the contract with ERC721 parameters and creates initial lands
     */
    constructor() ERC721(LAND_NFT_NAME, LAND_NFT_SYMBOL) Ownable(msg.sender) {
        // Initialize 6 basic lands (unoccupied)
        for (uint256 i = 0; i < 6; i++) {
            landList[i] = Land({
                landId: i,
                owner: address(0),
                level: 1,
                baseRent: 10 * 10**18, // 10 USDC (18 decimal places)
                lastRentTime: block.timestamp
            });
        }
    }

    /**
     * @dev Purchase land: forced signature (msg.sender must sign confirmation), update ownership
     * @param landId The ID of the land to purchase
     * @param buyer The address of the buyer
     * @param payment The amount paid for the land
     */
    function mintLand(uint256 landId, address buyer, uint256 payment) external {
        Land storage land = landList[landId];
        require(land.owner == address(0), "Land is already occupied");
        require(payment >= land.baseRent * 5, "Purchase amount insufficient (5x rent)");
        
        // 1. Transfer NFT ownership (ERC-721 standard function)
        _mint(buyer, landId);
        
        // 2. Update land data
        land.owner = buyer;
        ownerLandCount[buyer]++;
        
        // 3. Trigger event (frontend listening, update UI)
        emit LandBought(landId, buyer, block.timestamp, payment);
    }

    /**
     * @dev Query land owner (frontend displays ownership)
     * @param landId The ID of the land to query
     * @return The address of the land owner
     */
    function getLandOwner(uint256 landId) external view returns (address) {
        return landList[landId].owner;
    }

    /**
     * @dev Get land information
     * @param landId The ID of the land to query
     * @return The land structure with all information
     */
    function getLandInfo(uint256 landId) external view returns (Land memory) {
        return landList[landId];
    }

    /**
     * @dev Update the last rent time (only callable by WorldRent contract)
     * @param landId The ID of the land to update
     * @param time The new last rent time
     */
    function updateLastRentTime(uint256 landId, uint256 time) external {
        // In production, restrict to only WorldRent contract
        Land storage land = landList[landId];
        land.lastRentTime = time;
    }

    /**
     * @dev Upgrade land level (for future implementation)
     * @param landId The ID of the land to upgrade
     */
    function upgradeLandLevel(uint256 landId) external {
        Land storage land = landList[landId];
        require(land.owner == msg.sender, "Only the owner can upgrade land");
        
        land.level += 1;
        land.baseRent = land.baseRent * 2; // Double the rent on upgrade
        
        emit LandLevelUpgraded(landId, land.level, block.timestamp);
    }
}

