// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./LandNFT.sol";
import "./GameEnd.sol";

/**
 * @title GameRoom
 * @dev Implements the battle room and basic data for the Monad Monopoly game
 */
contract GameRoom is Ownable {
    // Room status enum
    enum RoomStatus { CREATED, FULL, IN_PROGRESS, ENDED }
    
    // Player in room structure
    struct PlayerInRoom {
        address playerAddr;       // Player wallet address (unique identifier)
        uint256 balance;          // Player's current funds (testnet USDC)
        uint256 currentPos;       // Player's current position (0-5, corresponding to 6 lands)
        bool isApprovedDice;      // Dice roll authorization status (true=authorized no-sign)
        uint256 approveExpiry;    // Authorization expiration (timestamp, seconds)
        uint256 consecutiveWins;  // Consecutive wins (for extra rewards)
    }
    
    // Room structure
    struct Room {
        uint256 roomId;           // Room ID (auto-incrementing)
        address creator;          // Room creator address
        PlayerInRoom[] players;   // List of players in the room (max 4)
        RoomStatus status;        // Room status
        uint256 currentTurn;      // Current turn (index, corresponding to players array)
        uint256 createTime;       // Room creation time
        uint256 entryFee;         // Entry fee (fixed 10 USDC, testnet)
    }
    
    // Storage variables
    uint256 public roomCount;
    mapping(uint256 => Room) public rooms;
    mapping(address => uint256) public playerRoomMap;
    mapping(uint256 => mapping(uint256 => uint256)) public diceRollHistory;
    
    // Contract references
    address public landNFTAddress;
    address payable public gameEndAddress;
    
    // Constants
    uint256 public constant entryFee = 10 * 10**18; // 10 USDC (18 decimal places)
    uint256 public constant initialBalance = 100 * 10**18; // 100 USDC initial balance
    
    // Events
    event RoomCreated(uint256 indexed roomId, address indexed creator, uint256 timestamp);
    event PlayerJoined(uint256 indexed roomId, address indexed player, uint256 timestamp);
    event DiceApproved(address indexed player, uint256 indexed roomId, uint256 expiry);
    event DiceRolled(address indexed player, uint256 indexed roomId, uint256 diceResult, uint256 newPosition);
    event LandPurchased(uint256 indexed roomId, uint256 indexed landId, address player, uint256 payment);
    
    /**
     * @dev Constructor initializes the contract
     */
    constructor() Ownable(msg.sender) {
        roomCount = 0;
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
     * @param _gameEndAddress The address of the GameEnd contract
     */
    function setGameEndAddress(address payable _gameEndAddress) external onlyOwner {
        gameEndAddress = _gameEndAddress;
    }
    
    /**
     * @dev Create room: initialize room data
     * @return The ID of the newly created room
     */
    function createRoom() external payable returns (uint256) {
        require(msg.value == entryFee, "Insufficient entry fee (10 USDC required)");
        
        uint256 newRoomId = roomCount + 1;
        
        // Create new room
        rooms[newRoomId].roomId = newRoomId;
        rooms[newRoomId].creator = msg.sender;
        rooms[newRoomId].status = RoomStatus.CREATED;
        rooms[newRoomId].currentTurn = 0;
        rooms[newRoomId].createTime = block.timestamp;
        rooms[newRoomId].entryFee = entryFee;
        
        // Add creator to player list, initialize funds (100 USDC)
        addPlayerToRoom(newRoomId, msg.sender);
        
        roomCount = newRoomId;
        
        emit RoomCreated(newRoomId, msg.sender, block.timestamp);
        
        return newRoomId;
    }
    
    /**
     * @dev Add player to room
     * @param roomId The ID of the room to add the player to
     * @param player The address of the player to add
     */
    function addPlayerToRoom(uint256 roomId, address player) internal {
        Room storage room = rooms[roomId];
        
        // Initialize player data
        PlayerInRoom memory newPlayer = PlayerInRoom({
            playerAddr: player,
            balance: initialBalance,
            currentPos: 0,
            isApprovedDice: false,
            approveExpiry: 0,
            consecutiveWins: 0
        });
        
        room.players.push(newPlayer);
        playerRoomMap[player] = roomId;
        
        // If room is full (4 players), update status
        if (room.players.length == 4) {
            room.status = RoomStatus.FULL;
        }
        
        emit PlayerJoined(roomId, player, block.timestamp);
    }
    
    /**
     * @dev Join existing room
     * @param roomId The ID of the room to join
     */
    function joinRoom(uint256 roomId) external payable {
        require(msg.value == entryFee, "Insufficient entry fee (10 USDC required)");
        require(rooms[roomId].status == RoomStatus.CREATED, "Room not available for joining");
        require(rooms[roomId].players.length < 4, "Room is full");
        require(playerRoomMap[msg.sender] == 0, "Already in a room");
        
        addPlayerToRoom(roomId, msg.sender);
    }
    
    /**
     * @dev Start game (change room status to IN_PROGRESS)
     * @param roomId The ID of the room to start
     */
    function startGame(uint256 roomId) external {
        Room storage room = rooms[roomId];
        require(msg.sender == room.creator, "Only creator can start game");
        require(room.status == RoomStatus.CREATED || room.status == RoomStatus.FULL, "Room not ready to start");
        require(room.players.length >= 2, "Need at least 2 players");
        
        room.status = RoomStatus.IN_PROGRESS;
    }
    
    /**
     * @dev Authorize dice roll: record authorization status and expiration (2 hours)
     * @param roomId The ID of the room to authorize for
     */
    function approveDice(uint256 roomId) external {
        require(playerRoomMap[msg.sender] == roomId, "Not in this room");
        
        Room storage room = rooms[roomId];
        for (uint256 i = 0; i < room.players.length; i++) {
            if (room.players[i].playerAddr == msg.sender) {
                room.players[i].isApprovedDice = true;
                room.players[i].approveExpiry = block.timestamp + 2 * 3600; // 2 hour expiration
                emit DiceApproved(msg.sender, roomId, room.players[i].approveExpiry);
                break;
            }
        }
    }
    
    /**
     * @dev Roll dice: read authorization status, no-sign/sign judgment
     * @param roomId The ID of the room to roll dice in
     * @return The dice roll result
     */
    function rollDice(uint256 roomId) external returns (uint256) {
        Room storage room = rooms[roomId];
        require(room.status == RoomStatus.IN_PROGRESS, "Game not in progress");
        
        // Find player in room
        uint256 playerIndex = 0;
        bool found = false;
        
        for (uint256 i = 0; i < room.players.length; i++) {
            if (room.players[i].playerAddr == msg.sender) {
                playerIndex = i;
                found = true;
                break;
            }
        }
        
        require(found, "Player not in this room");
        require(playerIndex == room.currentTurn, "Not your turn");
        
        PlayerInRoom storage player = room.players[playerIndex];
        
        // Verify authorization: unauthorized or expired requires signature (frontend guidance), authorized no-sign
        require(player.isApprovedDice && player.approveExpiry > block.timestamp, "Need authorization or re-signature");
        
        // Call VRF to get random number (1-6)
        // For testnet, simplify with pseudorandom
        uint256 diceResult = (uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender, block.prevrandao))) % 6) + 1;
        
        // Record dice roll history
        diceRollHistory[roomId][room.currentTurn] = diceResult;
        
        // Update player position
        updatePlayerPos(roomId, msg.sender, diceResult);
        
        // Update turn to next player
        room.currentTurn = (room.currentTurn + 1) % room.players.length;
        
        emit DiceRolled(msg.sender, roomId, diceResult, player.currentPos);
        
        return diceResult;
    }
    
    /**
     * @dev Update player position based on dice roll
     * @param roomId The ID of the room
     * @param player The address of the player
     * @param diceResult The result of the dice roll
     */
    function updatePlayerPos(uint256 roomId, address player, uint256 diceResult) internal {
        Room storage room = rooms[roomId];
        
        for (uint256 i = 0; i < room.players.length; i++) {
            if (room.players[i].playerAddr == player) {
                // Update position (circular 0-5)
                room.players[i].currentPos = (room.players[i].currentPos + diceResult) % 6;
                break;
            }
        }
    }
    
    /**
     * @dev Pay for land: deduct player funds, call LandNFT to mint land
     * @param roomId The ID of the room
     * @param landId The ID of the land to purchase
     */
    function payForLand(uint256 roomId, uint256 landId) external {
        Room storage room = rooms[roomId];
        require(room.status == RoomStatus.IN_PROGRESS, "Game not in progress");
        
        // Find player in room
        uint256 playerIndex = 0;
        bool found = false;
        
        for (uint256 i = 0; i < room.players.length; i++) {
            if (room.players[i].playerAddr == msg.sender) {
                playerIndex = i;
                found = true;
                break;
            }
        }
        
        require(found, "Player not in this room");
        
        PlayerInRoom storage player = room.players[playerIndex];
        
        // Verify player is at the land position
        require(player.currentPos == landId, "Player not at this land");
        
        // Verify land is unoccupied
        LandNFT landNFT = LandNFT(landNFTAddress);
        require(landNFT.getLandOwner(landId) == address(0), "Land already occupied");
        
        // Calculate payment (5x base rent)
        LandNFT.Land memory land = landNFT.getLandInfo(landId);
        uint256 payment = land.baseRent * 5;
        
        // Verify player has enough funds
        require(player.balance >= payment, "Insufficient funds");
        
        // Deduct payment from player's balance
        player.balance -= payment;
        
        // Call LandNFT to mint land
        landNFT.mintLand(landId, msg.sender, payment);
        
        emit LandPurchased(roomId, landId, msg.sender, payment);
        
        // Check if player is bankrupt (balance <= 0)
        if (player.balance <= 0) {
            // End game, determine winner
            GameEnd(gameEndAddress).judgeGameEnd(roomId);
        }
    }
    
    /**
     * @dev Get player in room
     * @param roomId The ID of the room
     * @param player The address of the player
     * @return The player in room structure
     */
    function getPlayerInRoom(uint256 roomId, address player) external view returns (PlayerInRoom memory) {
        Room storage room = rooms[roomId];
        
        for (uint256 i = 0; i < room.players.length; i++) {
            if (room.players[i].playerAddr == player) {
                return room.players[i];
            }
        }
        
        // Return empty structure if player not found
        return PlayerInRoom(address(0), 0, 0, false, 0, 0);
    }
    
    /**
     * @dev Get room information
     * @param roomId The ID of the room to query
     * @return The room structure with all information
     */
    function getRoomInfo(uint256 roomId) external view returns (Room memory) {
        return rooms[roomId];
    }
    
    /**
     * @dev Get room details (unpacked for external contracts)
     * @param roomId The ID of the room to query
     * @return The room details
     */
    function getRoomDetails(uint256 roomId) external view returns (
        uint256,
        address,
        PlayerInRoom[] memory,
        RoomStatus,
        uint256,
        uint256,
        uint256
    ) {
        Room memory room = rooms[roomId];
        return (
            room.roomId,
            room.creator,
            room.players,
            room.status,
            room.currentTurn,
            room.createTime,
            room.entryFee
        );
    }
    
    /**
     * @dev Update room status (only callable by GameEnd contract)
     * @param roomId The ID of the room to update
     * @param status The new status for the room
     */
    function updateRoomStatus(uint256 roomId, RoomStatus status) external {
        require(msg.sender == gameEndAddress, "Only GameEnd contract can call this function");
        rooms[roomId].status = status;
    }
    
    /**
     * @dev Receive function to accept ETH (for entry fees)
     */
    receive() external payable {}
}
