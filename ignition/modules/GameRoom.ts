import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const GameRoomModule = buildModule("GameRoomModule", (m) => {
  // 部署 GameRoom 合约
  const gameRoom = m.contract("GameRoom", []);

  return { gameRoom };
});

export default GameRoomModule;
