pragma solidity ^0.8.24;

import "./interfaces/IERC20.sol";

/// @notice Minimal constant-product AMM pair for educational/testing use.
/// @dev Not production-ready: no protocol fee, oracle, permit, or flash-swap protection.
contract DexPair {
    address public immutable token0;
    address public immutable token1;

    uint112 private reserve0;
    uint112 private reserve1;

    uint256 public totalLiquidity;
    mapping(address => uint256) public liquidityOf;

    uint256 private unlocked = 1;
    modifier lock() {
        require(unlocked == 1, "PAIR: LOCKED");
        unlocked = 0;
        _;
        unlocked = 1;
    }

    constructor(address token0_, address token1_) {
        require(token0_ != token1_ && token0_ != address(0) && token1_ != address(0), "PAIR: BAD_TOKENS");
        token0 = token0_;
        token1 = token1_;
    }

    function getReserves() external view returns (uint112, uint112) {
        return (reserve0, reserve1);
    }

    function addLiquidity(address provider, uint256 amount0, uint256 amount1)
        external
        lock
        returns (uint256 liquidity)
    {
        require(msg.sender == provider, "PAIR: PROVIDER_ONLY");
        require(amount0 > 0 && amount1 > 0, "PAIR: ZERO_AMOUNT");

        uint256 balance0 = IERC20(token0).balanceOf(address(this));
        uint256 balance1 = IERC20(token1).balanceOf(address(this));
        require(balance0 >= uint256(reserve0) + amount0, "PAIR: BAD_BALANCE0");
        require(balance1 >= uint256(reserve1) + amount1, "PAIR: BAD_BALANCE1");

        if (totalLiquidity == 0) {
            liquidity = _sqrt(amount0 * amount1);
            require(liquidity > 0, "PAIR: INSUFFICIENT_LIQUIDITY");
        } else {
            uint256 liq0 = amount0 * totalLiquidity / reserve0;
            uint256 liq1 = amount1 * totalLiquidity / reserve1;
            liquidity = liq0 < liq1 ? liq0 : liq1;
        }

        require(liquidity > 0, "PAIR: INSUFFICIENT_LIQUIDITY");
        totalLiquidity += liquidity;
        liquidityOf[provider] += liquidity;
        _update(balance0, balance1);
    }

    function removeLiquidity(address provider, uint256 liquidity)
        external
        lock
        returns (uint256 amount0, uint256 amount1)
    {
        require(msg.sender == provider, "PAIR: PROVIDER_ONLY");
        require(liquidity > 0 && liquidityOf[provider] >= liquidity, "PAIR: BAD_LIQUIDITY");

        uint256 balance0 = IERC20(token0).balanceOf(address(this));
        uint256 balance1 = IERC20(token1).balanceOf(address(this));

        amount0 = liquidity * balance0 / totalLiquidity;
        amount1 = liquidity * balance1 / totalLiquidity;
        require(amount0 > 0 && amount1 > 0, "PAIR: INSUFFICIENT_OUTPUT");

        liquidityOf[provider] -= liquidity;
        totalLiquidity -= liquidity;

        require(IERC20(token0).transfer(provider, amount0), "PAIR: TRANSFER0");
        require(IERC20(token1).transfer(provider, amount1), "PAIR: TRANSFER1");

        _update(
            IERC20(token0).balanceOf(address(this)),
            IERC20(token1).balanceOf(address(this))
        );
    }

    function swapExactInput(
        address tokenIn,
        uint256 amountIn,
        uint256 minAmountOut,
        address recipient
    ) external lock returns (uint256 amountOut) {
        require(recipient != address(0), "PAIR: BAD_RECIPIENT");
        require(amountIn > 0, "PAIR: ZERO_INPUT");
        require(tokenIn == token0 || tokenIn == token1, "PAIR: BAD_TOKEN");

        bool zeroForOne = tokenIn == token0;
        uint256 reserveIn = zeroForOne ? reserve0 : reserve1;
        uint256 reserveOut = zeroForOne ? reserve1 : reserve0;
        address tokenOut = zeroForOne ? token1 : token0;

        uint256 balanceIn = IERC20(tokenIn).balanceOf(address(this));
        uint256 actualIn = balanceIn - reserveIn;
        require(actualIn >= amountIn, "PAIR: INPUT_NOT_RECEIVED");

        // 0.30% LP fee.
        uint256 amountInWithFee = amountIn * 997;
        amountOut = (amountInWithFee * reserveOut) /
            (reserveIn * 1000 + amountInWithFee);

        require(amountOut >= minAmountOut && amountOut < reserveOut, "PAIR: SLIPPAGE");

        require(IERC20(tokenOut).transfer(recipient, amountOut), "PAIR: TRANSFER_OUT");

        _update(
            IERC20(token0).balanceOf(address(this)),
            IERC20(token1).balanceOf(address(this))
        );
    }

    function _update(uint256 balance0, uint256 balance1) internal {
        require(balance0 <= type(uint112).max && balance1 <= type(uint112).max, "PAIR: RESERVE_OVERFLOW");
        reserve0 = uint112(balance0);
        reserve1 = uint112(balance1);
    }

    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }
}
