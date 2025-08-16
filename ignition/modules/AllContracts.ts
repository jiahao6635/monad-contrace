import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const AllContractsModule = buildModule("AllContractsModule", (m) => {
  // 1. 部署 LandNFT (独立合约)
  const landNFT = m.contract("LandNFT", []);
  
  // 2. 部署 FragmentNFT (需要基础URI)
  const baseURI = "ipfs://QmfPZXtV8VZqNQQfDLuJHkfJJZJCeYhm4TrcaM6QRcQFmw/{id}.json";
  const fragmentNFT = m.contract("FragmentNFT", [baseURI]);
  
  // 3. 部署 GameEnd (需要 FragmentNFT 地址)
  const gameEnd = m.contract("GameEnd", [fragmentNFT]);
  
  // 4. 部署 GameRoom (独立合约)
  const gameRoom = m.contract("GameRoom", []);
  
  // 5. 部署 WorldRent (需要 LandNFT 地址)
  const worldRent = m.contract("WorldRent", [landNFT]);

  // 6. 设置合约间的地址引用
  // FragmentNFT 设置 LandNFT 地址
  m.call(fragmentNFT, "setLandNFTAddress", [landNFT]);
  
  // FragmentNFT 设置 GameEnd 地址
  m.call(fragmentNFT, "setGameEndContract", [gameEnd]);
  
  // GameEnd 设置 GameRoom 地址
  m.call(gameEnd, "setGameRoomAddress", [gameRoom]);
  
  // GameRoom 设置 LandNFT 地址
  m.call(gameRoom, "setLandNFTAddress", [landNFT]);
  
  // GameRoom 设置 GameEnd 地址
  m.call(gameRoom, "setGameEndAddress", [gameEnd]);

  return {
    landNFT,
    fragmentNFT,
    gameEnd,
    gameRoom,
    worldRent,
  };
});

export default AllContractsModule;
