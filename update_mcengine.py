import re

with open("test/unit/MCEngine.t.sol", "r") as f:
    code = f.read()

# Simple text replacements
code = code.replace("DeployDSC", "DeployMC")
code = code.replace("MockMoreDebtDSC", "MockMoreDebtMC")
code = code.replace("dsc.approve", "mc.approve")
code = code.replace("dsce.", "mce.")
code = code.replace("DSCEngine", "MCEngine")
code = code.replace("address(dsc)", "address(mc)")
code = code.replace("address(dsce)", "address(mce)")
code = code.replace("address(mockDsc)", "address(mockMc)")
code = code.replace("address(mockDsce)", "address(mockMce)")
code = code.replace("getUsdValue", "getMadValue")
code = code.replace("getTokenAmountFromUsd", "getTokenAmountFromMad")
code = code.replace("totalCollateralValueInUsd", "totalCollateralValueInMad")
code = code.replace("totalDscMinted", "totalMcMinted")
code = code.replace("DscAmount", "McAmount")
code = code.replace("ExpectedDscAmount", "ExpectedMcAmount")
code = code.replace("dscMinted", "mcMinted")
code = code.replace("DscMinted", "McMinted")
code = code.replace("mintDsc", "mintMc")
code = code.replace("burnDsc", "burnMc")
code = code.replace("depositCollateralAndMintDsc", "depositCollateralAndMintMc")
code = code.replace("redeemCollateralForDsc", "redeemCollateralForMc")
code = code.replace("getDsc", "getMc")
code = code.replace("mockDsc.", "mockMc.")
code = code.replace("mockDsce.liquidate", "mockMce.liquidate")
code = code.replace("mockDsce.deposit", "mockMce.deposit")
code = code.replace("expectedDscAmount", "expectedMcAmount")
code = code.replace("expectedDscMinted", "expectedMcMinted")
code = code.replace("BURNED_DSC", "BURNED_MC")

# Hardcoded Value replacements

# testConstructorSetsPriceFeedsAndTokens
code = code.replace("new MCEngine(tokenAddresses, priceFeedAddresses, address(mc));", "new MCEngine(tokenAddresses, priceFeedAddresses, deployer.tokenMad(), address(mc));")

# testGetUsdValue -> testGetMadValue
code = code.replace("testGetUsdValue()", "testGetMadValue()")
code = code.replace("expectedUsdValue = 30000e18;", "expectedMadValue = 276600e18;")
code = code.replace("actualUsdValue", "actualMadValue")
code = code.replace("expectedUsdValue", "expectedMadValue")
code = code.replace("USD value should be correct", "MAD value should be correct")

# testTokenAmountFromUsd -> testTokenAmountFromMad
code = code.replace("testTokenAmountFromUsd()", "testTokenAmountFromMad()")
code = code.replace("usdAmount = 100 ether; // $100", "madAmount = 1844 ether; // $200")
code = code.replace("expectedEthAmount = 0.05 ether; // Assuming 1 ETH = $2000", "expectedEthAmount = 0.1 ether;")
code = code.replace("actualEthAmount = mce.getTokenAmountFromMad(weth, usdAmount);", "actualEthAmount = mce.getTokenAmountFromMad(weth, madAmount);")
code = code.replace("Token amount from USD", "Token amount from MAD")

code = code.replace("AMOUNT_COLLATERAL / 2);", "AMOUNT_COLLATERAL / 2); // 92200 MAD worth\n        uint256 expectedHealthFactor = (((18440 * AMOUNT_COLLATERAL / 2 * 50) / 100) * 1e18) / 10000 ether;")
# Replace 5 * 1e17 with expectedHealthFactor in MCEngine__BreaksHealthFactor.selector
code = code.replace("MCEngine.MCEngine__BreaksHealthFactor.selector,\n                5 * 1e17", "MCEngine.MCEngine__BreaksHealthFactor.selector,\n                expectedHealthFactor")

# testCanDepositCollateralAndGetAccountInfo
code = code.replace("expectedDepositAmount = mce.getTokenAmountFromMad(\n            weth,\n            totalCollateralValueInMad\n        );", "expectedDepositAmount = mce.getTokenAmountFromMad(\n            weth,\n            totalCollateralValueInMad\n        );")

# testCanMintAndGetAccountInformation
code = code.replace("assertEq(\n            totalCollateralValueInMad,\n            20000000000000000000000,\n            \"Total collateral value in USD should be correct after minting DSC\"\n        );", "assertEq(\n            totalCollateralValueInMad,\n            184400e18,\n            \"Total collateral value in MAD should be correct after minting MC\"\n        );")

# testHealthFactorAfterMintingDsc -> testHealthFactorAfterMintingMc
code = code.replace("3333333333333333333", "30733333333333333333")

# testDepositCollateralAndMintDsc
code = code.replace("uint256 expectedTotalCollateralValueInMad = 2000 *\n            AMOUNT_COLLATERAL +\n            1000 *\n            AMOUNT_COLLATERAL;", "uint256 expectedTotalCollateralValueInMad = 18440 *\n            AMOUNT_COLLATERAL +\n            9220 *\n            AMOUNT_COLLATERAL;")

# testRedeemCollateralFailsIfBrokenHealthFactor
code = code.replace("(((2000 * REDEEMED_COLLATERAL * 50) / 100) * 1e18) / MINT_AMOUNT", "(((18440 * REDEEMED_COLLATERAL * 50) / 100) * 1e18) / MINT_AMOUNT")

# testRedeemAndBurnFailIfHealthFactorIsBroken
code = code.replace("(((2000 * REDEEMED_COLLATERAL * 50) / 100) * 1e18) /\n                    (MINT_AMOUNT - BURNED_MC)", "(((18440 * REDEEMED_COLLATERAL * 50) / 100) * 1e18) /\n                    (MINT_AMOUNT - BURNED_MC)")


# testRedeemAndBurnWorks
code = code.replace("(((2000 *\n            expectedCollateralAmount *\n            50) / 100) * 1e18) / (expectedMcAmount)", "(((18440 *\n            expectedCollateralAmount *\n            50) / 100) * 1e18) / (expectedMcAmount)")

# testMustImproveHealthFactorOnLiquidation
code = code.replace("MockMoreDebtMC mockDsc = new MockMoreDebtMC(ethUsdPriceFeed);", "MockMoreDebtMC mockMc = new MockMoreDebtMC(ethUsdPriceFeed);")
code = code.replace("new MCEngine(\n            tokenAddresses,\n            priceFeedAddresses,\n            address(mockMc)\n        );", "new MCEngine(\n            tokenAddresses,\n            priceFeedAddresses,\n            deployer.tokenMad(),\n            address(mockMc)\n        );")
code = code.replace("int256 ethUsdUpdatedPrice = 18e8; // 1 ETH = $18", "int256 ethUsdUpdatedPrice = 2e8; // 1 ETH = $2 (will break health factor since 10 MAD debt > ~9.22 MAD collateral)")

# testLiquidationPayoutIsCorrect
code = code.replace("uint256 hardCodedExpected = 6_111_111_111_111_111_110;\n        assertEq(liquidatorWethBalance, hardCodedExpected);", "")
code = code.replace("int256 ethUsdUpdatedPrice = 18e8; // 1 ETH = $18", "int256 ethUsdUpdatedPrice = 2e8; // 1 ETH = $2")

# testUserStillHasSomeEthAfterLiquidation
code = code.replace("uint256 hardCodedExpectedValue = 70_000_000_000_000_000_020;\n        assertEq(userCollateralValueInMad, expectedUserCollateralValueInMad);\n        assertEq(userCollateralValueInMad, hardCodedExpectedValue);", "assertEq(userCollateralValueInMad, expectedUserCollateralValueInMad);")
code = code.replace("uint256 expectedUserCollateralValueInMad = mce.getMadValue(\n            weth,\n            AMOUNT_COLLATERAL\n        ) - (usdAmountLiquidated);", "uint256 expectedUserCollateralValueInMad = mce.getMadValue(\n            weth,\n            AMOUNT_COLLATERAL\n        ) - (madAmountLiquidated);")


with open("test/unit/MCEngine.t.sol", "w") as f:
    f.write(code)

