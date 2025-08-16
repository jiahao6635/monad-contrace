import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const LandNFTModule = buildModule("LandNFTModule", (m) => {
  // 部署 LandNFT 合约
  const landNFT = m.contract("LandNFT", []);

  return { landNFT };
});

export default LandNFTModule;
