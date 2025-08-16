// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "./LandNFT.sol";

/**
 * @title FragmentNFT
 * @dev Implements the fragment NFT system for the Monad Monopoly game
 */
contract FragmentNFT is ERC1155, Ownable {
    // Fragment type enum (only 1 type, used for land synthesis)
    enum FragmentType { LAND_FRAGMENT }
    
    // Fragment NFT metadata
    struct Fragment {
        uint256 fragmentId;            // Fragment ID (auto-incrementing)
        FragmentType fragmentType;     // Fragment type (fixed as LAND_FRAGMENT)
        uint256 requiredForSynthesis;  // Number required to synthesize a complete land (2 fragments)
        address mintedFrom;            // Source contract of the fragment (e.g., GameEnd.sol)
        uint256 mintTime;              // Generation time
    }
    
    // Storage variables
    string public constant FRAGMENT_NFT_URI = "ipfs://QmfPZXtV8VZqNQQfDLuJHkfJJZJCeYhm4TrcaM6QRcQFmw/{id}.json"; // Example IPFS URI
    uint256 public fragmentCount;
    mapping(uint256 => Fragment) public fragmentList;
    mapping(address => mapping(uint256 => uint256)) public playerFragmentBalance;
    
    // Contract references
    address public landNFTAddress;
    address public gameEndContract;
    
    // Events
    event FragmentMinted(address indexed winner, uint256 indexed fragmentId, uint256 timestamp);
    event LandSynthesized(address indexed player, uint256 indexed landId, uint256[] fragmentIds);
    
    // Modifiers
    modifier onlyGameEndContract() {
        require(msg.sender == gameEndContract, "Only GameEnd contract can call this function");
        _;
    }
    
    /**
     * @dev Constructor initializes the contract with ERC1155 parameters
     * @param uri The base URI for token metadata
     */
    constructor(string memory uri) ERC1155(uri) Ownable(msg.sender) {
        fragmentCount = 0;
    }
    
    /**
     * @dev Set the LandNFT contract address
     * @param _landNFTAddress The address of the LandNFT contract
     */
    function setLandNFTAddress(address _landNFTAddress) external onlyOwner {
        landNFTAddress = _landNFTAddress;
    }
    
    /**
     * @dev Set the GameEnd contract address
     * @param _gameEndContract The address of the GameEnd contract
     */
    function setGameEndContract(address _gameEndContract) external onlyOwner {
        gameEndContract = _gameEndContract;
    }
    
    /**
     * @dev Generate fragment: only callable by GameEnd.sol (battle victory reward)
     * @param winner The address of the player who won the battle
     */
    function mintFragment(address winner) external onlyGameEndContract {
        uint256 newFragmentId = fragmentCount + 1;
        
        // Initialize fragment data
        fragmentList[newFragmentId] = Fragment({
            fragmentId: newFragmentId,
            fragmentType: FragmentType.LAND_FRAGMENT,
            requiredForSynthesis: 2,
            mintedFrom: msg.sender,
            mintTime: block.timestamp
        });
        
        // Mint 1 fragment to the winner (ERC-1155 standard function)
        _mint(winner, newFragmentId, 1, "");
        
        // Update player fragment balance
        playerFragmentBalance[winner][newFragmentId]++;
        fragmentCount = newFragmentId;
        
        emit FragmentMinted(winner, newFragmentId, block.timestamp);
    }
    
    /**
     * @dev Get an unoccupied land ID for synthesis
     * @return An unoccupied land ID
     */
    function getUnoccupiedLandId() internal view returns (uint256) {
        LandNFT landNFT = LandNFT(landNFTAddress);
        
        // Check each land to find an unoccupied one
        for (uint256 i = 0; i < 6; i++) {
            address owner = landNFT.getLandOwner(i);
            if (owner == address(0)) {
                return i;
            }
        }
        
        // If all lands are occupied, return the first one (for simplicity in testnet)
        return 0;
    }
    
    /**
     * @dev Synthesize land: verify fragment quantity, burn fragments and call LandNFT to mint complete land
     * @param player The address of the player
     * @param fragmentIds The IDs of the fragments to use
     */
    function synthesizeLand(address player, uint256[] calldata fragmentIds) external {
        // Verify: at least 2 fragments
        require(fragmentIds.length >= 2, "At least 2 fragments required");
        
        uint256 totalFragment = 0;
        for (uint256 i = 0; i < fragmentIds.length; i++) {
            totalFragment += playerFragmentBalance[player][fragmentIds[i]];
        }
        
        require(totalFragment >= 2, "Insufficient fragments");
        
        // 1. Burn fragments (ERC-1155 standard function)
        uint256 burnCount = 0;
        for (uint256 i = 0; i < fragmentIds.length && burnCount < 2; i++) {
            uint256 fragmentId = fragmentIds[i];
            if (playerFragmentBalance[player][fragmentId] > 0) {
                _burn(player, fragmentId, 1);
                playerFragmentBalance[player][fragmentId]--;
                burnCount++;
            }
        }
        
        // 2. Call LandNFT to mint complete land (randomly assign an unoccupied land)
        uint256 landId = getUnoccupiedLandId();
        LandNFT(landNFTAddress).mintLand(landId, player, 0); // Synthesis is free, no payment required
        
        emit LandSynthesized(player, landId, fragmentIds);
    }
    
    /**
     * @dev Get fragment information
     * @param fragmentId The ID of the fragment to query
     * @return The fragment structure with all information
     */
    function getFragmentInfo(uint256 fragmentId) external view returns (Fragment memory) {
        return fragmentList[fragmentId];
    }
}
