pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  mapping(address => mapping(address => uint256)) private _allowance;

  address[] private _holders;
  mapping(address => uint256) private _holderPos;

  mapping(address => uint256) private _withdrawableDividend;

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowance[owner][spender];
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowance[msg.sender][spender] = value;
    return true;
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    uint256 allowed = _allowance[from][msg.sender];
    require(allowed >= value, "insufficient allowance");
    if (allowed != uint256(-1)) {
      _allowance[from][msg.sender] = allowed.sub(value);
    }
    _transfer(from, to, value);
    return true;
  }

  function mint() external payable override {
    require(msg.value > 0, "no eth");
    _mintBalance(msg.sender, msg.value);
  }

  function burn(address payable dest) external override {
    uint256 bal = balanceOf[msg.sender];
    require(bal > 0, "no balance");
    _burnBalance(msg.sender, bal);
    (bool ok, ) = dest.call{ value: bal }("");
    require(ok, "eth transfer failed");
  }

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > _holders.length) {
      return address(0);
    }
    return _holders[index.sub(1)];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "no eth");
    require(totalSupply > 0, "no supply");

    uint256 len = _holders.length;
    uint256 distributed = 0;

    for (uint256 i = 0; i < len; i = i.add(1)) {
      address h = _holders[i];
      uint256 bal = balanceOf[h];
      require(bal > 0, "invariant");

      uint256 share;
      if (i == len.sub(1)) {
        share = msg.value.sub(distributed);
      } else {
        share = msg.value.mul(bal).div(totalSupply);
        distributed = distributed.add(share);
      }

      _withdrawableDividend[h] = _withdrawableDividend[h].add(share);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _withdrawableDividend[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amt = _withdrawableDividend[msg.sender];
    require(amt > 0, "nothing to withdraw");
    _withdrawableDividend[msg.sender] = 0;
    (bool ok, ) = dest.call{ value: amt }("");
    require(ok, "eth transfer failed");
  }

  function _transfer(address from, address to, uint256 value) internal {
    require(to != address(0), "zero to");
    if (value == 0) {
      return;
    }

    uint256 fromBal = balanceOf[from];
    require(fromBal >= value, "insufficient balance");

    uint256 toBalBefore = balanceOf[to];

    balanceOf[from] = fromBal.sub(value);
    balanceOf[to] = toBalBefore.add(value);

    _syncHolder(from, fromBal.sub(value));
    _syncHolder(to, toBalBefore.add(value));
  }

  function _mintBalance(address to, uint256 amount) internal {
    totalSupply = totalSupply.add(amount);
    uint256 toBefore = balanceOf[to];
    balanceOf[to] = toBefore.add(amount);
    _syncHolder(to, toBefore.add(amount));
  }

  function _burnBalance(address from, uint256 amount) internal {
    totalSupply = totalSupply.sub(amount);
    uint256 fromBefore = balanceOf[from];
    balanceOf[from] = fromBefore.sub(amount);
    _syncHolder(from, fromBefore.sub(amount));
  }

  function _syncHolder(address account, uint256 newBalance) internal {
    uint256 pos = _holderPos[account];
    bool was = pos > 0;
    bool nowNonZero = newBalance > 0;

    if (was && !nowNonZero) {
      uint256 idx = pos.sub(1);
      uint256 lastIdx = _holders.length.sub(1);
      address moved = _holders[lastIdx];
      _holders[idx] = moved;
      _holderPos[moved] = pos;
      _holders.pop();
      _holderPos[account] = 0;
    } else if (!was && nowNonZero) {
      _holders.push(account);
      _holderPos[account] = _holders.length;
    }
  }

  receive() external payable {
    revert();
  }
}
