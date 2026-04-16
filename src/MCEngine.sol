// SPDX-License-Identifier: MIT

pragma solidity ^0.8.33;

import {MCoin} from "./MCoin.sol";
import {
    ReentrancyGuard
} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {
    AggregatorV3Interface
} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {TokenMad} from "./Oracle/TokenMad.sol";

/**
 * @title MCEngine: Moroccan Stable Coin Engine
 * @author Hamza Mantrach
 * @notice This is the implementation of the MCEngine contract,
 * which serves as the core engine for the Moroccan Stable Coin (MSC) system.
 * The MCEngine is responsible for managing the collateralization and minting of MSC tokens,
 * ensuring that the system remains stable and secure. It interacts with the MCoin contract
 * to facilitate the minting and burning of MSC tokens based on the collateral provided by
 * users. The MCEngine also includes mechanisms for maintaining the peg of MSC to the
 * Moroccan Dirham, as well as handling liquidations and other critical functions necessary
 * for the operation of a decentralized stablecoin.
 */
contract MCEngine is ReentrancyGuard {
    ///////////////
    // Errors    //
    ///////////////

    error MCEngine__NeedsMoreThanZero();
    error MCEngine__TokenAddressesAndPriceFeedAddressesMustBeSameLength();
    error MCEngine__NotAllowedToken();
    error MCEngine__TransferFailed();
    error MCEngine__BreaksHealthFactor(uint256 healthFactor);
    error MCEngine__MintFailed();
    error MCEngine__HealthFactorOk();
    error MCEngine__HealthFactorNotImproved();

    /////////////////////
    // State Variables //
    /////////////////////
    uint256 private constant ADDITIONAL_FEED_PRECISION = 1e10; // Chainlink price feeds have 8 decimals, we want to convert it to 18 decimals to be consistent with the rest of the system
    uint256 private constant PRECISION = 1e18; // 18 decimals of precision for all calculations
    uint256 private constant LIQUIDATION_THRESHOLD = 50; // If the value of the collateral falls below 200% of the minted MC, the position can be liquidated
    uint256 private constant MIN_HEALTH_FACTOR = 1e18; // A health factor of 1 means the position is at the liquidation threshold
    uint256 private constant LIQUIDATION_BONUS = 10; // If a position is liquidated, the liquidator receives a 10% bonus on the collateral they receive
    uint256 private constant LIQUIDATION_PRECISION = 100;

    mapping(address token => address priceFeed) private s_priceFeeds; // Mapping of collateral token addresses to their corresponding price feed addresses
    mapping(address user => mapping(address token => uint256 amount))
        private s_collateralDeposited; // Mapping of user addresses to their collateral deposits (token address => amount)
    mapping(address user => uint256 amountMcMinted) private s_mcMinted; // Mapping of user addresses to the amount of MC tokens they have minted

    TokenMad private tokenMad; // Instance of the TokenMad contract for price conversions

    address[] private s_collateralTokens; // Array of allowed collateral token addresses

    MCoin private immutable i_mc; // Instance of the moroccan DecentralizedStableCoin contract

    ///////////////
    // Events    //
    ///////////////

    event CollateralDeposited(
        address indexed user,
        address indexed token,
        uint256 indexed amount
    );
    event CollateralRedeemed(
        address indexed redeemedFrom,
        address indexed redeemedTo,
        address indexed token,
        uint256 amount
    );
    event MCMinted(
        address indexed mintedFrom,
        uint256 amount
    );
    event MCBurned(
        address indexed burnedFrom,
        uint256 amount
    );
    event liquidated(address indexed collateral, address indexed liquidator, address indexed user, uint256 debtToCover);

    ///////////////
    // Modifiers //
    ///////////////

    modifier moreThanZero(uint256 amount) {
        if (amount <= 0) {
            revert MCEngine__NeedsMoreThanZero();
        }
        _;
    }

    modifier isAllowedToken(address token) {
        if (s_priceFeeds[token] == address(0)) {
            revert MCEngine__NotAllowedToken();
        }
        _;
    }

    ///////////////
    // Functions //
    ///////////////

    constructor(
        address[] memory tokenAddresses,
        address[] memory priceFeedAddresses,
        TokenMad _tokenMad,
        address mcAddress
    ) {
        if (tokenAddresses.length != priceFeedAddresses.length) {
            revert MCEngine__TokenAddressesAndPriceFeedAddressesMustBeSameLength();
        }

        for (uint256 i = 0; i < tokenAddresses.length; i++) {
            s_priceFeeds[tokenAddresses[i]] = priceFeedAddresses[i];
            s_collateralTokens.push(tokenAddresses[i]);
        }
        i_mc = MCoin(mcAddress);
        tokenMad = _tokenMad;
    }

    ////////////////////////
    // External Functions //
    ////////////////////////

    /*
     * @notice follows CEI pattern (Checks, Effects, Interactions) to prevent reentrancy attacks
     * @notice Deposits collateral
     * @param tokenCollateralAddress The address of the collateral token
     * @param amountCollateral The amount of collateral to deposit
     */
    function depositCollateral(
        address tokenCollateralAddress,
        uint256 amountCollateral
    )
        public
        moreThanZero(amountCollateral)
        isAllowedToken(tokenCollateralAddress)
        nonReentrant
    {
        _depositCollateral(tokenCollateralAddress, amountCollateral);
    }

    /*
     * @notice follows CEI pattern (Checks, Effects, Interactions) to prevent reentrancy attacks
     * @notice Mints MC tokens based on the collateral deposited by the user
     * @param amountMcToMint The amount of MC tokens to mint
     */
    function mintMc(
        uint256 amountMcToMint
    ) public moreThanZero(amountMcToMint) nonReentrant {
        _mintMc(amountMcToMint);
    }

    /*
     * @notice This function allows users to deposit collateral and mint MC in a single transaction. It follows the CEI pattern (Checks, Effects, Interactions) to prevent reentrancy attacks.
     * @param tokenCollateralAddress The address of the collateral token
     * @param amountCollateral The amount of collateral to deposit
     * @param amountMcToMint The amount of MC tokens to mint
     */
    function depositCollateralAndMintMc(
        address tokenCollateralAddress,
        uint256 amountCollateral,
        uint256 amountMcToMint
    )
        external
        moreThanZero(amountMcToMint)
        moreThanZero(amountCollateral)
        isAllowedToken(tokenCollateralAddress)
        nonReentrant
    {
        _depositCollateral(tokenCollateralAddress, amountCollateral);
        _mintMc(amountMcToMint);
    }

    function burnMc(
        uint256 amountMcToBurn
    ) public moreThanZero(amountMcToBurn) nonReentrant {
        _burnMc(amountMcToBurn, msg.sender, msg.sender);
    }

    /*
     * @notice follows CEI pattern (Checks, Effects, Interactions) to prevent reentrancy attacks
     * @notice Redeems collateral
     * @param tokenCollateralAddress The address of the collateral token
     * @param amountCollateral The amount of collateral to redeem
     */
    function redeemCollateral(
        address tokenCollateralAddress,
        uint256 amountCollateral
    ) public moreThanZero(amountCollateral) nonReentrant {
        _redeemCollateral(
            tokenCollateralAddress,
            amountCollateral,
            msg.sender,
            msg.sender
        );
        _revertIfHealthFactorIsBroken(msg.sender);
    }

    /*
     * @notice This function allows users to burn MC and redeem collateral in a single transaction. It follows the CEI pattern (Checks, Effects, Interactions) to prevent reentrancy attacks.
     * @param amountMcToBurn The amount of MC tokens to burn
     * @param tokenCollateralAddress The address of the collateral token
     * @param amountCollateral The amount of collateral to redeem
     */
    function redeemCollateralForMc(
        uint256 amountMcToBurn,
        address tokenCollateralAddress,
        uint256 amountCollateral
    ) external {
        burnMc(amountMcToBurn);
        redeemCollateral(tokenCollateralAddress, amountCollateral);
    }

    /*
     * @notice This function allows users to liquidate undercollateralized positions. It follows the CEI pattern (Checks, Effects, Interactions) to prevent reentrancy attacks.
     * @param collateral The address of the collateral token
     * @param user The address of the user to liquidate
     * @param amount The amount of MC tokens to burn in order to liquidate a portion of the user's collateral
     */
    function liquidate(
        address collateral,
        address user,
        uint256 debtToCover
    ) external moreThanZero(debtToCover) nonReentrant {
        uint256 startingUserHealthFactor = _healthFactor(user);
        if (startingUserHealthFactor >= MIN_HEALTH_FACTOR) {
            revert MCEngine__HealthFactorOk();
        }
        uint256 tokenAmountFromDebtCovered = getTokenAmountFromMad(
            collateral,
            debtToCover
        );
        uint256 bonusCollateral = (tokenAmountFromDebtCovered *
            LIQUIDATION_BONUS) / 100;
        uint256 totalCollateralToRedeem = tokenAmountFromDebtCovered +
            bonusCollateral;

        _redeemCollateral(
            collateral,
            totalCollateralToRedeem,
            user,
            msg.sender
        );
        _burnMc(debtToCover, user, msg.sender);

        uint256 endingUserHealthFactor = _healthFactor(user);
        if (endingUserHealthFactor <= startingUserHealthFactor) {
            revert MCEngine__HealthFactorNotImproved();
        }
        _revertIfHealthFactorIsBroken(msg.sender);
        emit liquidated(collateral, msg.sender, user, debtToCover);
    }

    ///////////////////////////////////////
    // Private & Internal View Functions //
    ///////////////////////////////////////

    function _depositCollateral(
        address tokenCollateralAddress,
        uint256 amountCollateral
    ) private {
        s_collateralDeposited[msg.sender][
            tokenCollateralAddress
        ] += amountCollateral;
        
        bool success = IERC20(tokenCollateralAddress).transferFrom(
            msg.sender,
            address(this),
            amountCollateral
        );
        if (!success) {
            revert MCEngine__TransferFailed();
        }
        emit CollateralDeposited(
            msg.sender,
            tokenCollateralAddress,
            amountCollateral
        );
    }

    function _mintMc(uint256 amountMcToMint) private {
        s_mcMinted[msg.sender] += amountMcToMint;
        _revertIfHealthFactorIsBroken(msg.sender);
        bool minted = i_mc.mint(msg.sender, amountMcToMint);
        if (!minted) {
            revert MCEngine__MintFailed();
        }
        emit MCMinted(msg.sender, amountMcToMint);

    }

    function _burnMc(
        uint256 amountMcToBurn,
        address onBehalfOf,
        address mcFrom
    ) private {
        s_mcMinted[onBehalfOf] -= amountMcToBurn;
        bool success = i_mc.transferFrom(
            mcFrom,
            address(this),
            amountMcToBurn
        );
        if (!success) {
            revert MCEngine__TransferFailed();
        }
        i_mc.burn(amountMcToBurn);
        emit MCBurned(onBehalfOf, amountMcToBurn);
    }

    function _redeemCollateral(
        address tokenCollateralAddress,
        uint256 amountCollateral,
        address from,
        address to
    ) private {
        s_collateralDeposited[from][tokenCollateralAddress] -= amountCollateral;
        
        bool success = IERC20(tokenCollateralAddress).transfer(
            to,
            amountCollateral
        );
        if (!success) {
            revert MCEngine__TransferFailed();
        }
        emit CollateralRedeemed(
            from,
            to,
            tokenCollateralAddress,
            amountCollateral
        );
    }

    /* *
     * @notice calculates the health factor of a user based on their collateral and minted MC. The health factor is a measure of how close a user's position is to being undercollateralized and subject to liquidation. It is calculated as the ratio of the value of the user's collateral (adjusted for the liquidation threshold) to the amount of MC they have minted. A health factor above 1 means the user is safe, while a health factor below 1 means the user is undercollateralized and can be liquidated.
     * @param user The address of the user to calculate the health factor for
     * @return How close to liquidation the user is.
     * If the health factor is above 1, the user is safe. If it is below 1, the user is undercollateralized and can be liquidated.
     */
    function _getAccountInformation(
        address user
    )
        private
        view
        returns (uint256 totalMcMinted, uint256 totalCollateralValueInMad)
    {
        totalMcMinted = s_mcMinted[user];
        totalCollateralValueInMad = getAccountCollateralValue(user);
    }

    function _healthFactor(address user) private view returns (uint256) {
        (
            uint256 totalMcMinted,
            uint256 totalCollateralValueInMad
        ) = _getAccountInformation(user);

        if (totalMcMinted == 0) return type(uint256).max;

        uint256 collateralAdjustedForThreshold = (totalCollateralValueInMad *
            LIQUIDATION_THRESHOLD) / LIQUIDATION_PRECISION;

        return (collateralAdjustedForThreshold * PRECISION) / totalMcMinted;
    }

    function _revertIfHealthFactorIsBroken(address user) private view {
        uint256 userHealthFactor = _healthFactor(user);
        if (userHealthFactor < MIN_HEALTH_FACTOR) {
            revert MCEngine__BreaksHealthFactor(userHealthFactor);
        }
    }

    //////////////////////////////////////
    // Public & External View Functions //
    //////////////////////////////////////

    function getTokenAmountFromMad(
        address token,
        uint256 madAmount
    ) public view returns (uint256) {
        int256 price = tokenMad.getPrice(
            AggregatorV3Interface(s_priceFeeds[token])
        );

        return
            (madAmount * PRECISION) /
            (uint256(price) * ADDITIONAL_FEED_PRECISION);
    }

    function getAccountCollateralValue(
        address user
    ) public view returns (uint256) {
        uint256 totalCollateralValueInMad = 0;
        for (uint256 i = 0; i < s_collateralTokens.length; i++) {
            address token = s_collateralTokens[i];
            uint256 amount = s_collateralDeposited[user][token];
            totalCollateralValueInMad += getMadValue(token, amount);
        }

        return totalCollateralValueInMad;
    }

    function getMadValue(
        address token,
        uint256 amount
    ) public view returns (uint256) {
        int256 price = tokenMad.getPrice(
            AggregatorV3Interface(s_priceFeeds[token])
        );

        return
            (uint256(price) * amount * ADDITIONAL_FEED_PRECISION) / PRECISION;
    }

    function getCollateralTokens() public view returns (address[] memory) {
        return s_collateralTokens;
    }

    function getAccountInformation(
        address user
    )
        external
        view
        returns (uint256 totalMcMinted, uint256 totalCollateralValueInMad)
    {
        (totalMcMinted, totalCollateralValueInMad) = _getAccountInformation(
            user
        );
    }

    function getHealthFactor(address user) public view returns (uint256) {
        return _healthFactor(user);
    }

    function getMcMinted(address user) public view returns (uint256) {
        return s_mcMinted[user];
    }

    function getCollateralValue(
        address user,
        address token
    ) public view returns (uint256) {
        return s_collateralDeposited[user][token];
    }

    function getPrecision() external pure returns (uint256) {
        return PRECISION;
    }

    function getAdditionalFeedPrecision() external pure returns (uint256) {
        return ADDITIONAL_FEED_PRECISION;
    }

    function getLiquidationThreshold() external pure returns (uint256) {
        return LIQUIDATION_THRESHOLD;
    }

    function getLiquidationBonus() external pure returns (uint256) {
        return LIQUIDATION_BONUS;
    }

    function getLiquidationPrecision() external pure returns (uint256) {
        return LIQUIDATION_PRECISION;
    }

    function getMinHealthFactor() external pure returns (uint256) {
        return MIN_HEALTH_FACTOR;
    }

    function getCollateralTokenPriceFeed(
        address token
    ) external view returns (address) {
        return s_priceFeeds[token];
    }

    function getMc() external view returns (address) {
        return address(i_mc);
    }
}
