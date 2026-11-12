class AddressVisibilityStore {
  AddressVisibilityStore._();

  static final AddressVisibilityStore instance = AddressVisibilityStore._();

  final Set<int> _hiddenAddressIds = <int>{};

  void clear() => _hiddenAddressIds.clear();

  bool isHidden(int? addressId) {
    if (addressId == null) return false;
    return _hiddenAddressIds.contains(addressId);
  }

  void hide(int addressId) {
    _hiddenAddressIds.add(addressId);
  }

  void show(int addressId) {
    _hiddenAddressIds.remove(addressId);
  }
}
