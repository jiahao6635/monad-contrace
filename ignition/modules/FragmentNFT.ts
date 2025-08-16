import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const FragmentNFTModule = buildModule("FragmentNFTModule", (m) => {
  // FragmentNFT 的基础 URI
  const baseURI = m.getParameter("baseURI", "ipfs://QmfPZXtV8VZqNQQfDLuJHkfJJZJCeYhm4TrcaM6QRcQFmw/{id}.json");
  
  // 部署 FragmentNFT 合约
  const fragmentNFT = m.contract("FragmentNFT", [baseURI]);

  return { fragmentNFT };
});

export default FragmentNFTModule;
