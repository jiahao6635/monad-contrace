// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./LandNFT.sol";

/**
 * @title WorldRent
 * @dev Implements the world mode rent system for the Monad Monopoly game
 */
contract WorldRent is Ownable {
    // Rent record structure
    struct RentRecord {
        uint256 landId;          // Land ID
        address recipient;       // Rent recipient (land owner)
        uint256 rentAmount;      // Rent amount (testnet USDC)
        uint256 distributeTime;  // Distribution time
        bool isClaimed;          // Whether claimed (automatically claimed in testnet, fixed as true)
    }
    
    // Storage variables
    address public immutable landNFTAddress;
    mapping(uint256 => RentRecord[]) public rentRecords;
    uint256 public constant rentInterval = 300; // 5 minutes interval (testnet)
    uint256 public totalRentDistributed;
    
    // Events
    event RentDistributed(uint256 indexed landId, address indexed owner, uint256 amount, uint256 timestamp);
    
    /**
     * @dev Constructor initializes the contract with the LandNFT contract address
     * @param _landNFTAddress The address of the LandNFT contract
     */
    constructor(address _landNFTAddress) Ownable(msg.sender) {
        landNFTAddress = _landNFTAddress;
    }
    
    /**
     * @dev Automatically distribute rent: no signature, contract initiates (can be manually called for demonstration in testnet)
     * @param landId The ID of the land to distribute rent for
     */
    function distributeRent(uint256 landId) external {
        LandNFT landNFT = LandNFT(landNFTAddress);
        LandNFT.Land memory land = landNFT.getLandInfo(landId);
        
        require(land.owner != address(0), "Land is not activated");
        
        // Verify: more than the interval since last distribution
        require(block.timestamp - land.lastRentTime >= rentInterval, "Not time for rent distribution yet");
        
        // 1. Calculate rent (base rent, 5 USDC in testnet)
        uint256 rentAmount = 5 * 10**18;
        
        // 2. Transfer to land owner (no signature, contract initiates)
        // In a real implementation, this would use a stablecoin transfer
        // For testnet, we're using native token with the same value semantics
        (bool success, ) = land.owner.call{value: rentAmount}("");
        require(success, "Rent transfer failed");
        
        // 3. Record rent data
        RentRecord memory newRecord = RentRecord({
            landId: landId,
            recipient: land.owner,
            rentAmount: rentAmount,
            distributeTime: block.timestamp,
            isClaimed: true
        });
        
        rentRecords[landId].push(newRecord);
        totalRentDistributed += rentAmount;
        
        // 4. Update land last rent time
        landNFT.updateLastRentTime(landId, block.timestamp);
        
        emit RentDistributed(landId, land.owner, rentAmount, block.timestamp);
    }
    
    /**
     * @dev Query land rent history (frontend displays earnings)
     * @param landId The ID of the land to query
     * @return The rent records for the land
     */
    function getLandRentHistory(uint256 landId) external view returns (RentRecord[] memory) {
        return rentRecords[landId];
    }
    
    /**
     * @dev Receive function to accept ETH (for rent distribution)
     */
    receive() external payable {}
}
