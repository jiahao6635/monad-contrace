// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./FragmentNFT.sol";
import "./GameRoom.sol";

/**
 * @title GameEnd
 * @dev Implements the game end and reward system for the Monad Monopoly game
 */
contract GameEnd is Ownable {
    // Battle result structure
    struct GameResult {
        uint256 roomId;             // Battle room ID
        address winner;             // Winner address
        address[] losers;           // List of loser addresses
        uint256 endTime;            // Battle end time
        uint256 winnerBalance;      // Winner's final funds
        bool isRewardDistributed;   // Whether rewards have been distributed
    }
    
    // Storage variables
    address public immutable fragmentNFTAddress;
    address payable public gameRoomAddress;
    mapping(uint256 => GameResult) public gameResults;
    mapping(address => GameResult[]) public rewardHistory;
    
    // Events
    event GameJudged(uint256 indexed roomId, address indexed winner, address[] losers, uint256 timestamp);
    event ConsecutiveWinReward(address indexed winner, uint256 amount, uint256 consecutiveWins);
    
    // Modifiers
    modifier onlyGameRoom() {
        require(msg.sender == gameRoomAddress, "Only GameRoom contract can call this function");
        _;
    }
    
    /**
     * @dev Constructor initializes the contract with the FragmentNFT contract address
     * @param _fragmentNFTAddress The address of the FragmentNFT contract
     */
    constructor(address _fragmentNFTAddress) Ownable(msg.sender) {
        fragmentNFTAddress = _fragmentNFTAddress;
    }
    
    /**
     * @dev Set the GameRoom contract address
     * @param _gameRoomAddress The address of the GameRoom contract
     */
    function setGameRoomAddress(address payable _gameRoomAddress) external onlyOwner {
        gameRoomAddress = _gameRoomAddress;
    }
    
    /**
     * @dev Judge battle end: when 1 player is bankrupt (balance < 0)
     * @param roomId The ID of the room to judge
     * @return The address of the winner
     */
    function judgeGameEnd(uint256 roomId) external onlyGameRoom returns (address) {
        // Access GameRoom contract
        GameRoom gameRoom = GameRoom(gameRoomAddress);
        
        // Get room and player information
        (
            uint256 _roomId,
            address creator,
            GameRoom.PlayerInRoom[] memory players,
            GameRoom.RoomStatus status,
            uint256 currentTurn,
            uint256 createTime,
            uint256 entryFee
        ) = gameRoom.getRoomDetails(roomId);
        
        require(status == GameRoom.RoomStatus.IN_PROGRESS, "Battle not in progress");
        
        address winner;
        address[] memory losers = new address[](players.length - 1);
        uint256 maxBalance = 0;
        uint256 loserIndex = 0;
        
        // Iterate through players, find winner (highest balance) and losers
        for (uint256 i = 0; i < players.length; i++) {
            if (players[i].balance <= 0) {
                losers[loserIndex] = players[i].playerAddr;
                loserIndex++;
            } else if (players[i].balance > maxBalance) {
                maxBalance = players[i].balance;
                winner = players[i].playerAddr;
            }
        }
        
        // Record battle result
        GameResult memory newResult = GameResult({
            roomId: roomId,
            winner: winner,
            losers: losers,
            endTime: block.timestamp,
            winnerBalance: maxBalance,
            isRewardDistributed: false
        });
        
        gameResults[roomId] = newResult;
        rewardHistory[winner].push(newResult);
        
        // Update room status to ended
        gameRoom.updateRoomStatus(roomId, GameRoom.RoomStatus.ENDED);
        
        // Distribute rewards (fragments + consecutive win bonus)
        distributeReward(winner, roomId);
        
        emit GameJudged(roomId, winner, losers, block.timestamp);
        return winner;
    }
    
    /**
     * @dev Distribute rewards: call FragmentNFT to mint fragments, distribute consecutive win rewards
     * @param winner The address of the winner
     * @param roomId The ID of the room
     */
    function distributeReward(address winner, uint256 roomId) internal {
        GameResult storage result = gameResults[roomId];
        require(!result.isRewardDistributed, "Rewards already distributed");
        
        // 1. Distribute fragment rewards (call FragmentNFT contract)
        FragmentNFT(fragmentNFTAddress).mintFragment(winner);
        
        // 2. Distribute consecutive win rewards (2+ consecutive wins, extra 10 USDC)
        uint256 consecutiveWins = getConsecutiveWins(winner);
        if (consecutiveWins >= 2) {
            uint256 rewardAmount = 10 * 10**18;
            // In a real implementation, this would use a stablecoin transfer
            // For testnet, we're using native token with the same value semantics
            (bool success, ) = winner.call{value: rewardAmount}("");
            require(success, "Consecutive win reward transfer failed");
            emit ConsecutiveWinReward(winner, rewardAmount, consecutiveWins);
        }
        
        result.isRewardDistributed = true;
    }
    
    /**
     * @dev Calculate player's consecutive wins
     * @param player The address of the player
     * @return The number of consecutive wins
     */
    function getConsecutiveWins(address player) internal view returns (uint256) {
        GameResult[] memory results = rewardHistory[player];
        if (results.length < 2) return 0;
        
        uint256 consecutive = 1;
        for (uint256 i = results.length - 1; i > 0; i--) {
            // Determination: interval between previous battle end and current battle < 24 hours, considered consecutive
            if (results[i].endTime - results[i-1].endTime <= 24 * 3600) {
                consecutive++;
            } else {
                break;
            }
        }
        
        return consecutive;
    }
    
    /**
     * @dev Get game result
     * @param roomId The ID of the room to query
     * @return The game result structure with all information
     */
    function getGameResult(uint256 roomId) external view returns (GameResult memory) {
        return gameResults[roomId];
    }
    
    /**
     * @dev Receive function to accept ETH (for reward distribution)
     */
    receive() external payable {}
}
