pragma solidity ^0.8.24;

import "./interfaces/IERC20.sol";
import "./DexFactory.sol";
import "./DexPair.sol";

contract DexRouter {
    DexFactory public immutable factory;

    constructor(address factory_) {
        require(factory_ != address(0), "ROUTER: ZERO_FACTORY");
        factory = DexFactory(factory_);
    }

    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountA,
        uint256 amountB,
        uint256 minLiquidity
    ) external returns (uint256 liquidity) {
        address pair = _pair(tokenA, tokenB);
        require(pair != address(0), "ROUTER: PAIR_MISSING");

        (address token0, ) = _sort(tokenA, tokenB);
        uint256 amount0 = tokenA == token0 ? amountA : amountB;
        uint256 amount1 = tokenA == token0 ? amountB : amountA;

        require(IERC20(tokenA).transferFrom(msg.sender, pair, amountA), "ROUTER: TRANSFER_A");
        require(IERC20(tokenB).transferFrom(msg.sender, pair, amountB), "ROUTER: TRANSFER_B");

        liquidity = DexPair(pair).addLiquidity(msg.sender, amount0, amount1);
        require(liquidity >= minLiquidity, "ROUTER: LIQUIDITY_SLIPPAGE");
    }

    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 minAmountA,
        uint256 minAmountB
    ) external returns (uint256 amountA, uint256 amountB) {
        address pair = _pair(tokenA, tokenB);
        require(pair != address(0), "ROUTER: PAIR_MISSING");

        (uint256 amount0, uint256 amount1) = DexPair(pair).removeLiquidity(msg.sender, liquidity);
        (address token0, ) = _sort(tokenA, tokenB);

        amountA = tokenA == token0 ? amount0 : amount1;
        amountB = tokenA == token0 ? amount1 : amount0;

        require(amountA >= minAmountA && amountB >= minAmountB, "ROUTER: SLIPPAGE");
    }

    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 minAmountOut,
        address[] calldata path,
        address recipient
    ) external returns (uint256 amountOut) {
        require(path.length == 2, "ROUTER: TWO_TOKEN_PATH_ONLY");
        require(recipient != address(0), "ROUTER: BAD_RECIPIENT");

        address pair = _pair(path[0], path[1]);
        require(pair != address(0), "ROUTER: PAIR_MISSING");

        require(
            IERC20(path[0]).transferFrom(msg.sender, pair, amountIn),
            "ROUTER: TRANSFER_IN"
        );

        amountOut = DexPair(pair).swapExactInput(
            path[0],
            amountIn,
            minAmountOut,
            recipient
        );
    }

    function _pair(address tokenA, address tokenB) internal view returns (address) {
        return factory.getPair(tokenA, tokenB);
    }

    function _sort(address tokenA, address tokenB)
        internal
        pure
        returns (address token0, address token1)
    {
        require(tokenA != tokenB, "ROUTER: IDENTICAL_TOKENS");
        (token0, token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
    }
}
