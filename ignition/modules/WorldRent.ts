import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const WorldRentModule = buildModule("WorldRentModule", (m) => {
  // 从参数获取 LandNFT 地址
  const landNFTAddress = m.getParameter("landNFTAddress");
  
  // 部署 WorldRent 合约
  const worldRent = m.contract("WorldRent", [landNFTAddress]);

  return { worldRent };
});

export default WorldRentModule;
