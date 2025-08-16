# Monad Monopoly 游戏合约部署指南

## 快速开始

### 1. 环境准备

1. 复制环境变量文件：
```bash
cp .env.example .env
```

2. 在 `.env` 文件中填入你的私钥：
```
PRIVATE_KEY=your_private_key_here_without_0x_prefix
```

### 2. 安装依赖和编译

```bash
npm install
npm run compile
```

### 3. 部署到 Monad 测试网

```bash
npm run deploy:monad
```

### 4. 验证合约 (可选)

```bash
npm run verify
```

## 详细说明

### 合约架构

项目包含以下核心合约：

1. **LandNFT**: 土地 NFT 合约，管理游戏中的土地所有权
2. **FragmentNFT**: 碎片 NFT 合约，实现 ERC1155 多份额代币
3. **GameEnd**: 游戏结束判定合约，处理游戏结果和奖励分发
4. **GameRoom**: 游戏房间合约，管理玩家和游戏状态
5. **WorldRent**: 世界模式租金系统合约

### 部署顺序

合约按以下顺序部署并配置：

1. 部署 `LandNFT` (独立合约)
2. 部署 `FragmentNFT` (使用默认 URI)
3. 部署 `GameEnd` (传入 FragmentNFT 地址)
4. 部署 `GameRoom` (独立合约)
5. 部署 `WorldRent` (传入 LandNFT 地址)
6. 配置合约间的地址引用：
   - FragmentNFT 设置 LandNFT 和 GameEnd 地址
   - GameEnd 设置 GameRoom 地址
   - GameRoom 设置 LandNFT 和 GameEnd 地址

### 网络配置

- **网络**: Monad Testnet
- **RPC URL**: https://testnet-rpc.monad.xyz
- **Chain ID**: 10143
- **区块浏览器**: https://testnet.monadexplorer.com

### 可用脚本

- `npm run compile`: 编译所有合约
- `npm run deploy:monad`: 部署到 Monad 测试网
- `npm run deploy:local`: 部署到本地网络
- `npm run verify`: 验证已部署的合约

### 注意事项

1. 确保钱包有足够的测试代币用于部署
2. 部署完成后，记录所有合约地址用于前端集成
3. 私钥请妥善保管，不要提交到代码库

### 获取测试代币

请访问 Monad 测试网水龙头获取测试代币用于部署和交互。

## 故障排除

如果部署失败，请检查：
1. 私钥格式是否正确（不包含 0x 前缀）
2. 网络连接是否正常
3. 钱包余额是否充足
4. Gas 费用设置是否合理
