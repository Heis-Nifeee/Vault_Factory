// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Import the standard ERC20 interface so we can interact with tokens
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// Import SafeERC20 for safer token transfers, prevents failures from non-standard ERC20 implementations
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/// @title Vault
/// @notice Vault contract allows deposits of ERC20 tokens, tracks user balances, and total liquidity
contract Vault {
    // Attach SafeERC20 functions to IERC20 token instances (like safeTransfer, safeTransferFrom)
    using SafeERC20 for IERC20;

    // ----------------------
    // Custom errors for gas efficiency
    // ----------------------
    error NotFactory();  // Thrown when a function restricted to the factory is called by anyone else
    error ZeroAmount();  // Thrown when attempting to deposit 0 tokens
    error ZeroAddress(); // Thrown when a zero address (0x0) is provided

    // ----------------------
    // State variables
    // ----------------------
    IERC20  public asset;    // ERC20 token this vault accepts
    address public factory;  // Factory contract allowed to call certain functions

    uint256 public totalLiquidity;              // Total tokens held by this vault
    mapping(address => uint256) public userDeposits; // Tracks each user's deposits

    // ----------------------
    // Events
    // ----------------------
    event Deposited(address indexed user, uint256 amount); // Emitted every time tokens are deposited

    // ----------------------
    // Modifiers
    // ----------------------
    modifier onlyFactory() {
        // Ensure only the factory contract can call certain functions
        if (msg.sender != factory) revert NotFactory();
        _;
    }

    // ----------------------
    // Constructor
    // ----------------------
    constructor(address _asset, address _factory) {
        // Check that neither the token nor factory address is zero
        if (_asset == address(0) || _factory == address(0)) revert ZeroAddress();

        asset   = IERC20(_asset); // Set the ERC20 token the vault will accept
        factory = _factory;       // Set the factory address
    }

    // ----------------------
    // Public functions
    // ----------------------
    /// @notice Users call this function to deposit tokens into the vault
    /// @param amount Amount of ERC20 tokens to deposit
    function deposit(uint256 amount) external {
        // Prevent zero token deposits
        if (amount == 0) revert ZeroAmount();

        // Transfer tokens safely from the user to this contract
        asset.safeTransferFrom(msg.sender, address(this), amount);

        // Record deposit internally (update userDeposits and totalLiquidity)
        _record(msg.sender, amount);
    }

    // ----------------------
    // Factory functions
    // ----------------------
    /// @notice Factory can call this function to record a deposit on behalf of a user
    /// @param user Address of the user
    /// @param amount Amount deposited
    function recordDeposit(address user, uint256 amount) external onlyFactory {
        // Ensure user address is not zero
        if (user == address(0)) revert ZeroAddress();

        // Prevent recording zero deposits
        if (amount == 0) revert ZeroAmount();

        // Record the deposit internally
        _record(user, amount);
    }

    // ----------------------
    // View functions
    // ----------------------
    /// @notice Returns current ERC20 balance of the vault
    function balance() external view returns (uint256) {
        // Query the ERC20 token balance of this vault contract
        return asset.balanceOf(address(this));
    }

    // ----------------------
    // Internal functions
    // ----------------------
    /// @notice Internal function that updates user and vault balances
    /// @param user Address of the depositor
    /// @param amount Amount deposited
    function _record(address user, uint256 amount) internal {
        // Update user's total deposited balance
        userDeposits[user] += amount;

        // Update total liquidity held by vault
        totalLiquidity += amount;

        // Emit a deposit event
        emit Deposited(user, amount);
    }
}