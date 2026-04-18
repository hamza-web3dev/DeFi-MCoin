// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {DeployMC} from "../../script/DeployMC.s.sol";
import {MCoin} from "../../src/MCoin.sol";
import {Test} from "forge-std/Test.sol";
import {MCEngine} from "../../src/MCEngine.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {ERC20Mock} from "../../test/mocks/ERC20Mock.sol";

import {
    MockV3Aggregator
} from "@chainlink/contracts/src/v0.8/tests/MockV3Aggregator.sol";
import {MockMoreDebtMC} from "../mocks/MockMoreDebtMC.sol";
import {TokenMad} from "../../src/Oracle/TokenMad.sol";

contract MCEngineTest is Test {
    DeployMC deployer;
    MCoin mc;
    MCEngine mce;
    HelperConfig config;
    address ethUsdPriceFeed;
    address btcUsdPriceFeed;
    address weth;
    address wbtc;

    address public USER = makeAddr("user");
    uint256 public constant AMOUNT_COLLATERAL = 10 ether;
    uint256 public constant REDEEMED_COLLATERAL = 0.1 ether;
    uint256 public constant STARTING_ERC20_BALANCE = 20 ether;
    uint256 public constant MINT_AMOUNT = 3000 * 1e18;
    uint256 public constant BURNED_MC = 100 * 1e18;
    uint256 public constant BURNED_AMOUNT = 1000 * 1e18;

    uint256 amountToMint = 100 ether;
    uint256 public constant MIN_HEALTH_FACTOR = 1e18;
    uint256 public constant LIQUIDATION_THRESHOLD = 50;

    // Liquidation
    address public liquidator = makeAddr("liquidator");
    uint256 public collateralToCover = 20 ether;

    function setUp() public {
        deployer = new DeployMC();
        (mc, mce, config) = deployer.run();
        (ethUsdPriceFeed, btcUsdPriceFeed, weth, wbtc, ) = config
            .activeNetworkConfig();

        ERC20Mock(weth).mint(USER, STARTING_ERC20_BALANCE);
        ERC20Mock(wbtc).mint(USER, STARTING_ERC20_BALANCE);
    }

    //////////////////////////////
    // Constructor Tests /////////
    //////////////////////////////

    address[] public tokenAddresses;
    address[] public priceFeedAddresses;

    function testConstructorSetsPriceFeedsAndTokens() public {
        tokenAddresses.push(weth);
        priceFeedAddresses.push(ethUsdPriceFeed);
        priceFeedAddresses.push(btcUsdPriceFeed);
        TokenMad mad = deployer.tokenMad();
        vm.expectRevert(
            MCEngine
                .MCEngine__TokenAddressesAndPriceFeedAddressesMustBeSameLength
                .selector
        );
        new MCEngine(tokenAddresses, priceFeedAddresses, mad, address(mc));
    }

    //////////////////////////////
    // Price Tests ///////////////
    //////////////////////////////

    function testGetMadValue() public view {
        uint256 ethAmount = 15e18; // 15 ETH
        uint256 expectedMadValue = 276600e18; // Assuming 1 ETH = $2000
        uint256 actualMadValue = mce.getMadValue(weth, ethAmount);
        assertEq(
            actualMadValue,
            expectedMadValue,
            "MAD value should be correct"
        );
    }

    function testTokenAmountFromMad() public view {
        uint256 madAmount = 1844 ether; // $200
        uint256 expectedEthAmount = 0.1 ether;
        uint256 actualEthAmount = mce.getTokenAmountFromMad(weth, madAmount);
        assertEq(
            actualEthAmount,
            expectedEthAmount,
            "Token amount from MAD should be correct"
        );
    }

    //////////////////////////////
    // Deposit Collateral Tests //
    //////////////////////////////

    function testRevertsIfCollateralZero() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL); // Mint 10 WETH to USER

        vm.expectRevert(MCEngine.MCEngine__NeedsMoreThanZero.selector);
        mce.depositCollateral(weth, 0);
        vm.stopPrank();
    }

    function testRevertsIfCollateralNotAllowed() public {
        ERC20Mock randomToken = new ERC20Mock(
            "Random Token",
            "RND",
            USER,
            AMOUNT_COLLATERAL
        );

        vm.startPrank(USER);
        vm.expectRevert(MCEngine.MCEngine__NotAllowedToken.selector);
        mce.depositCollateral(address(randomToken), AMOUNT_COLLATERAL);
        vm.stopPrank();
    }

    modifier depositCollateral() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        mce.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        _;
    }

    function testCanDepositCollateralAndGetAccountInfo()
        public
        depositCollateral
    {
        (uint256 totalMcMinted, uint256 totalCollateralValueInMad) = mce
            .getAccountInformation(USER);

        assertEq(
            totalMcMinted,
            0,
            "Total MC minted should be 0 after depositing collateral"
        );

        uint256 expectedDepositAmount = mce.getTokenAmountFromMad(
            weth,
            totalCollateralValueInMad
        );
        assertEq(
            AMOUNT_COLLATERAL,
            expectedDepositAmount,
            "Total collateral value in MAD should be correct after depositing collateral"
        );
    }

    //////////////////////////////
    // Minting DSC Tests /////////
    //////////////////////////////

    modifier mintMc() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        mce.depositCollateralAndMintMc(weth, AMOUNT_COLLATERAL, MINT_AMOUNT);
        vm.stopPrank();
        _;
    }

    function testMintDsc() public mintMc {
        uint256 mcMinted = mce.getMcMinted(USER);
        assertEq(mcMinted, MINT_AMOUNT, "MC minted should be correct");
    }

    function testCanMintAndGetAccountInformation() public mintMc {
        (uint256 totalMcMinted, uint256 totalCollateralValueInMad) = mce
            .getAccountInformation(USER);

        assertEq(
            totalMcMinted,
            3000000000000000000000,
            "Total MC minted should be correct after minting MC"
        );

        assertEq(
            totalCollateralValueInMad,
            184400e18,
            "Total collateral value in MAD should be correct after minting MC"
        );
    }

    function testHealthFactorAfterMintingDsc() public mintMc {
        vm.startPrank(USER);
        uint256 healthFactor = mce.getHealthFactor(USER);
        assertEq(healthFactor, 30733333333333333333);
        vm.stopPrank();
    }

    function testMintDscRevertsIfHealthFactorIsBroken() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        mce.depositCollateral(weth, AMOUNT_COLLATERAL / 2); // 92200 MAD worth
        uint256 expectedHealthFactor = (((18440 *
            (AMOUNT_COLLATERAL / 2) *
            50) / 100) * 1e18) / 100000 ether;
        vm.expectRevert(
            abi.encodeWithSelector(
                MCEngine.MCEngine__BreaksHealthFactor.selector,
                expectedHealthFactor
            )
        );
        mce.mintMc(100000 ether);
        vm.stopPrank();
    }
    //////////////////////////////
    // Mint And Deposit Tests ////
    //////////////////////////////

    function testDepositCollateralAndMintDsc() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        ERC20Mock(wbtc).approve(address(mce), AMOUNT_COLLATERAL);

        mce.depositCollateralAndMintMc(weth, AMOUNT_COLLATERAL, MINT_AMOUNT);
        mce.depositCollateralAndMintMc(wbtc, AMOUNT_COLLATERAL, MINT_AMOUNT);

        (uint256 totalMcMinted, uint256 totalCollateralValueInMad) = mce
            .getAccountInformation(USER);
        uint256 HealthFactor = mce.getHealthFactor(USER);

        uint256 expectedMcMinted = MINT_AMOUNT * 2;
        uint256 expectedTotalCollateralValueInMad = 18440 *
            AMOUNT_COLLATERAL +
            9220 *
            AMOUNT_COLLATERAL;
        uint256 expectedHealthFactore = (((expectedTotalCollateralValueInMad *
            50) / 100) * 1e18) / expectedMcMinted;

        assertEq(totalMcMinted, expectedMcMinted);
        assertEq(totalCollateralValueInMad, expectedTotalCollateralValueInMad);
        assertEq(HealthFactor, expectedHealthFactore);
    }

    //////////////////////////////
    // Burning DSC Tests /////////
    //////////////////////////////

    function testBurnDscRevertIfZero() public {
        vm.expectRevert(MCEngine.MCEngine__NeedsMoreThanZero.selector);
        mce.burnMc(0);
    }

    function testBurnDsc() public mintMc {
        vm.startPrank(USER);
        mc.approve(address(mce), MINT_AMOUNT);
        mce.burnMc(BURNED_AMOUNT);
        uint256 McMinted = mce.getMcMinted(USER);
        uint256 expectedMcMinted = MINT_AMOUNT - BURNED_AMOUNT;

        assertEq(McMinted, expectedMcMinted);
        vm.stopPrank();
    }

    function testCantBurnMoreThanUserHasMinted() public {
        vm.startPrank(USER);
        mc.approve(address(mce), MINT_AMOUNT);
        vm.expectRevert();
        mce.burnMc(BURNED_AMOUNT);
    }

    //////////////////////////////
    // Redeem Collateral Tests ///
    //////////////////////////////

    function testRedeemFailsWhenAmountZero() public {
        vm.expectRevert(MCEngine.MCEngine__NeedsMoreThanZero.selector);
        mce.redeemCollateral(weth, 0);
    }

    modifier redeemCollateral() {
        vm.startPrank(USER);
        mce.redeemCollateral(weth, REDEEMED_COLLATERAL);
        vm.stopPrank();
        _;
    }

    function testRedeemCollateralRevertWhenUnsifficientAmount() public mintMc {
        vm.startPrank(USER);
        vm.expectRevert();
        mce.redeemCollateral(weth, AMOUNT_COLLATERAL + 1);
        vm.stopPrank();
    }

    function testRedeemCollateralFailsIfBrokenHealthFactor() public mintMc {
        vm.startPrank(USER);
        vm.expectRevert(
            abi.encodeWithSelector(
                MCEngine.MCEngine__BreaksHealthFactor.selector,
                (((18440 * REDEEMED_COLLATERAL * 50) / 100) * 1e18) /
                    MINT_AMOUNT
            )
        );
        mce.redeemCollateral(weth, AMOUNT_COLLATERAL - REDEEMED_COLLATERAL);
        vm.stopPrank();
    }

    function testRedeemCollateralWorks() public mintMc redeemCollateral {
        vm.startPrank(USER);
        uint256 CollateralValue = mce.getCollateralValue(USER, weth);
        uint256 expectedCollateralValue = AMOUNT_COLLATERAL -
            REDEEMED_COLLATERAL;

        vm.assertEq(CollateralValue, expectedCollateralValue);
    }

    //////////////////////////////
    // Redeem And Burn Tests /////
    //////////////////////////////

    function testRedeemAndBurnFailIfUnsificcientDsc() public {
        vm.startPrank(USER);
        vm.expectRevert();
        mce.redeemCollateralForMc(MINT_AMOUNT, weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
    }

    function testRedeemAndBurnFailIfBurnAmountIsZero() public {
        vm.startPrank(USER);
        vm.expectRevert(MCEngine.MCEngine__NeedsMoreThanZero.selector);
        mce.redeemCollateralForMc(0, weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
    }

    function testRedeemAndBurnFailIfRedeemAmountIsZero() public mintMc {
        vm.startPrank(USER);

        /**
                Cz WHEN I DO THE BURN, I SEND THE DSC TO THE ADDRESS OF DSCENGINE FIRST,
                THEN THE ADDRESS SEND IT TO THE NULL ADDRESS, THIS IS WHAT BURNS MEAN!!
                SO I NEED TO DO THE ALLOWANCE FOR THE TRANSACTION
                FROM MSG.SENDER TO ADDRESS (THIS)
         */
        mc.approve(address(mce), MINT_AMOUNT);
        vm.expectRevert(MCEngine.MCEngine__NeedsMoreThanZero.selector);
        mce.redeemCollateralForMc(BURNED_MC, weth, 0);
        vm.stopPrank();
    }

    function testRedeemAndBurnFailIfRedeemCollateralSurpassDepositedCollateral()
        public
        mintMc
    {
        vm.startPrank(USER);
        mc.approve(address(mce), MINT_AMOUNT);
        vm.expectRevert();
        mce.redeemCollateralForMc(BURNED_MC, weth, AMOUNT_COLLATERAL + 1);
        vm.stopPrank();
    }

    function testRedeemAndBurnFailIfHealthFactorIsBroken() public mintMc {
        vm.startPrank(USER);
        mc.approve(address(mce), MINT_AMOUNT);
        vm.expectRevert(
            abi.encodeWithSelector(
                MCEngine.MCEngine__BreaksHealthFactor.selector,
                (((18440 * REDEEMED_COLLATERAL * 50) / 100) * 1e18) /
                    (MINT_AMOUNT - BURNED_MC)
            )
        );
        mce.redeemCollateralForMc(
            BURNED_MC,
            weth,
            AMOUNT_COLLATERAL - REDEEMED_COLLATERAL
        );
        vm.stopPrank();
    }

    function testRedeemAndBurnWorks() public mintMc {
        vm.startPrank(USER);
        mc.approve(address(mce), MINT_AMOUNT);

        mce.redeemCollateralForMc(BURNED_AMOUNT, weth, REDEEMED_COLLATERAL);

        uint256 McAmount = mce.getMcMinted(USER);
        uint256 CollateralAmount = mce.getCollateralValue(USER, weth);
        uint256 HealthFactor = mce.getHealthFactor(USER);

        uint256 expectedMcAmount = MINT_AMOUNT - BURNED_AMOUNT;
        uint256 expectedCollateralAmount = AMOUNT_COLLATERAL -
            REDEEMED_COLLATERAL;
        uint256 expectedHealthFactor = (((18440 *
            expectedCollateralAmount *
            50) / 100) * 1e18) / (expectedMcAmount);

        vm.assertEq(McAmount, expectedMcAmount, "MC Amount Should be equal");
        vm.assertEq(
            CollateralAmount,
            expectedCollateralAmount,
            "Collateral Amount Should be equal"
        );
        vm.assertEq(
            HealthFactor,
            expectedHealthFactor,
            "Health Factor Should be equal"
        );

        vm.stopPrank();
    }
    ///////////////////////
    // Liquidation Tests //
    ///////////////////////

    // This test needs it's own setup
    function testMustImproveHealthFactorOnLiquidation() public {
        // Arrange - Setup
        MockMoreDebtMC mockMc = new MockMoreDebtMC(ethUsdPriceFeed);
        tokenAddresses = [weth];
        priceFeedAddresses = [ethUsdPriceFeed];
        address owner = msg.sender;
        vm.prank(owner);
        MCEngine mockMce = new MCEngine(
            tokenAddresses,
            priceFeedAddresses,
            deployer.tokenMad(),
            address(mockMc)
        );
        mockMc.transferOwnership(address(mockMce));
        // Arrange - User
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mockMce), AMOUNT_COLLATERAL);
        mockMce.depositCollateralAndMintMc(
            weth,
            AMOUNT_COLLATERAL,
            amountToMint
        );
        vm.stopPrank();

        // Arrange - Liquidator
        collateralToCover = 1 ether;
        ERC20Mock(weth).mint(liquidator, collateralToCover);

        vm.startPrank(liquidator);
        ERC20Mock(weth).approve(address(mockMce), collateralToCover);
        uint256 debtToCover = 10 ether;
        mockMce.depositCollateralAndMintMc(
            weth,
            collateralToCover,
            amountToMint
        );
        mockMc.approve(address(mockMce), debtToCover);
        // Act
        int256 ethUsdUpdatedPrice = 2e8; // 1 ETH = $2 (will break health factor since 10 MAD debt > ~9.22 MAD collateral)
        MockV3Aggregator(ethUsdPriceFeed).updateAnswer(ethUsdUpdatedPrice);
        // Act/Assert
        vm.expectRevert(MCEngine.MCEngine__HealthFactorNotImproved.selector);
        mockMce.liquidate(weth, USER, debtToCover);
        vm.stopPrank();
    }

    function testCantLiquidateGoodHealthFactor() public mintMc {
        ERC20Mock(weth).mint(liquidator, collateralToCover);

        vm.startPrank(liquidator);
        ERC20Mock(weth).approve(address(mce), collateralToCover);
        mce.depositCollateralAndMintMc(weth, collateralToCover, amountToMint);
        mc.approve(address(mce), amountToMint);

        vm.expectRevert(MCEngine.MCEngine__HealthFactorOk.selector);
        mce.liquidate(weth, USER, amountToMint);
        vm.stopPrank();
    }

    modifier liquidated() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        mce.depositCollateralAndMintMc(weth, AMOUNT_COLLATERAL, amountToMint);
        vm.stopPrank();
        int256 ethUsdUpdatedPrice = 2e8; // 1 ETH = $2 (will break health factor since 10 MAD debt > ~9.22 MAD collateral)

        MockV3Aggregator(ethUsdPriceFeed).updateAnswer(ethUsdUpdatedPrice);
        uint256 userHealthFactor = mce.getHealthFactor(USER);

        ERC20Mock(weth).mint(liquidator, collateralToCover);

        vm.startPrank(liquidator);
        ERC20Mock(weth).approve(address(mce), collateralToCover);
        mce.depositCollateralAndMintMc(weth, collateralToCover, amountToMint);
        mc.approve(address(mce), amountToMint);
        mce.liquidate(weth, USER, amountToMint); // We are covering their whole debt
        vm.stopPrank();
        _;
    }

    function testLiquidationPayoutIsCorrect() public liquidated {
        uint256 liquidatorWethBalance = ERC20Mock(weth).balanceOf(liquidator);
        uint256 expectedWeth = mce.getTokenAmountFromMad(weth, amountToMint) +
            ((mce.getTokenAmountFromMad(weth, amountToMint) *
                mce.getLiquidationBonus()) / mce.getLiquidationPrecision());

        assertEq(liquidatorWethBalance, expectedWeth);
    }

    function testUserStillHasSomeEthAfterLiquidation() public liquidated {
        // Get how much WETH the user lost
        uint256 amountLiquidated = mce.getTokenAmountFromMad(
            weth,
            amountToMint
        ) +
            ((mce.getTokenAmountFromMad(weth, amountToMint) *
                mce.getLiquidationBonus()) / mce.getLiquidationPrecision());

        uint256 madAmountLiquidated = mce.getMadValue(weth, amountLiquidated);
        uint256 expectedUserCollateralValueInMad = mce.getMadValue(
            weth,
            AMOUNT_COLLATERAL
        ) - (madAmountLiquidated);

        (, uint256 userCollateralValueInMad) = mce.getAccountInformation(USER);
        assertApproxEqAbs(
            userCollateralValueInMad,
            expectedUserCollateralValueInMad,
            1
        );
    }

    function testLiquidatorTakesOnUsersDebt() public liquidated {
        (uint256 liquidatorMcMinted, ) = mce.getAccountInformation(liquidator);
        assertEq(liquidatorMcMinted, amountToMint);
    }

    function testUserHasNoMoreDebt() public liquidated {
        (uint256 userMcMinted, ) = mce.getAccountInformation(USER);
        assertEq(userMcMinted, 0);
    }

    ///////////////////////////////////
    // View & Pure Function Tests //
    //////////////////////////////////
    function testGetCollateralTokenPriceFeed() public view {
        address priceFeed = mce.getCollateralTokenPriceFeed(weth);
        assertEq(priceFeed, ethUsdPriceFeed);
    }

    function testGetCollateralTokens() public view {
        address[] memory collateralTokens = mce.getCollateralTokens();
        assertEq(collateralTokens[0], weth);
    }

    function testGetMinHealthFactor() public view {
        uint256 minHealthFactor = mce.getMinHealthFactor();
        assertEq(minHealthFactor, MIN_HEALTH_FACTOR);
    }

    function testGetLiquidationThreshold() public view {
        uint256 liquidationThreshold = mce.getLiquidationThreshold();
        assertEq(liquidationThreshold, LIQUIDATION_THRESHOLD);
    }

    function testGetAccountCollateralValueFromInformation()
        public
        depositCollateral
    {
        (, uint256 collateralValue) = mce.getAccountInformation(USER);
        uint256 expectedCollateralValue = mce.getMadValue(
            weth,
            AMOUNT_COLLATERAL
        );
        assertEq(collateralValue, expectedCollateralValue);
    }

    function testGetCollateralBalanceOfUser() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        mce.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        uint256 collateralBalance = mce.getCollateralValue(USER, weth);
        assertEq(collateralBalance, AMOUNT_COLLATERAL);
    }

    function testGetAccountCollateralValue() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(mce), AMOUNT_COLLATERAL);
        mce.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        uint256 collateralValue = mce.getAccountCollateralValue(USER);
        uint256 expectedCollateralValue = mce.getMadValue(
            weth,
            AMOUNT_COLLATERAL
        );
        assertEq(collateralValue, expectedCollateralValue);
    }

    function testGetMc() public view {
        address mcAddress = mce.getMc();
        assertEq(mcAddress, address(mc));
    }
}
