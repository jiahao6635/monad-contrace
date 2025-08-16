import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const GameEndModule = buildModule("GameEndModule", (m) => {
  // 从参数获取 FragmentNFT 地址
  const fragmentNFTAddress = m.getParameter("fragmentNFTAddress");
  
  // 部署 GameEnd 合约
  const gameEnd = m.contract("GameEnd", [fragmentNFTAddress]);

  return { gameEnd };
});

export default GameEndModule;
