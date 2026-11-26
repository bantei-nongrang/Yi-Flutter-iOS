import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/cart_checkout_arguments.dart';
import 'package:yi_app/Models/cart_screen_arguments.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Services/address_api_service.dart';
import 'package:yi_app/Services/address_visibility_store.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({
    super.key,
    this.arguments = const CartScreenArguments(),
  });

  final CartScreenArguments arguments;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final AddressApiService _addressApiService = AddressApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();

  bool _isLoading = true;
  bool _showSelectionUi = false;
  String? _errorMessage;
  List<UserAddress> _addresses = const [];
  UserAddress? _selectedAddress;
  bool _didAutoOpenReview = false;

  bool get _needsLogin =>
      _errorMessage == 'Session expired. Please login again.' ||
      _errorMessage == 'Please login to view addresses.';

  bool get _isSelectionMode => widget.arguments.forceSelection;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) {
        throw StateError('Please login to view addresses.');
      }

      final addresses = await _addressApiService.fetchAddresses(
        sanctumToken: token,
      );
      final filteredAddresses = addresses
          .where((address) => !AddressVisibilityStore.instance.isHidden(
                address.id,
              ))
          .toList();

      if (!mounted) return;
      final selectedAddress = _resolveSelectedAddress(filteredAddresses);
      setState(() {
        _addresses = filteredAddresses;
        _selectedAddress = selectedAddress;
        _showSelectionUi = _isSelectionMode || selectedAddress == null;
      });

      if (!_isSelectionMode && selectedAddress != null && !_didAutoOpenReview) {
        _didAutoOpenReview = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _openReview(selectedAddress);
        });
      }
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;
      setState(() {
        _errorMessage = statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not load addresses.';
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _errorMessage = exception.toString().replaceFirst('Bad state: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  UserAddress? _resolveSelectedAddress(List<UserAddress> addresses) {
    final selectedId =
        widget.arguments.selectedAddress?.id ?? _selectedAddress?.id;
    if (selectedId != null) {
      for (final address in addresses) {
        if (address.id == selectedId) return address;
      }
    }

    for (final address in addresses) {
      if (address.isPrimary == true) return address;
    }

    if (addresses.length == 1) return addresses.first;

    return null;
  }

  Future<void> _addNewAddress() async {
    await Navigator.of(context).pushNamed('/user/address');
    await _loadAddresses();
  }

  Future<void> _editAddress(UserAddress address) async {
    final result = await Navigator.of(context).pushNamed(
      '/user/address',
      arguments: address,
    );
    await _loadAddresses();
    if (!mounted || result is! UserAddress) return;
    setState(() {
      if (_selectedAddress?.id == result.id) {
        _selectedAddress = result;
      }
    });
  }

  Future<void> _continueToCart() async {
    final address = _selectedAddress;
    if (address == null) {
      _showMessage('Please select a delivery address.');
      return;
    }

    if (_isSelectionMode) {
      Navigator.of(context).pop(address);
      return;
    }

    await Navigator.of(context).pushNamed(
      '/cart/review',
      arguments: CartCheckoutArguments(address: address),
    );
  }

  void _selectAddress(UserAddress address) {
    setState(() {
      _selectedAddress = address;
      _errorMessage = null;
    });
  }

  Future<void> _openReview(UserAddress address) async {
    await Navigator.of(context).pushReplacementNamed(
      '/cart/review',
      arguments: CartCheckoutArguments(address: address),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showSelectionUi = _isSelectionMode || _showSelectionUi;
    final visibleAddresses = _orderedAddressesForSelection();
    final canContinue =
        _selectedAddress != null && !_isAddressDisabled(_selectedAddress!);

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: AppColors.greyWhiteColor,
        appBar: AppBar(
          title: const Text('Select Address'),
        ),
        body: SafeArea(
            top: false,
            child: RefreshIndicator(
              onRefresh: _loadAddresses,
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                children: [
                  _MessageCard(
                    message: _errorMessage!,
                    actionLabel: _needsLogin ? 'Login' : 'Retry',
                    onAction: _needsLogin
                        ? () => Navigator.of(context).pushNamed('/login')
                        : _loadAddresses,
                  ),
                ],
              ),
            )),
      );
    }

    if (!showSelectionUi) {
      return const Scaffold(
        backgroundColor: AppColors.greyWhiteColor,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(10),
            child: AddressLoadingList(),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Select Address'),
      ),
      body: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: _loadAddresses,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              children: [
                if (_isLoading)
                  const AddressLoadingList()
                else ...[
                  const _SectionTitle(title: 'Choose delivery address'),
                  if (_addresses.isEmpty)
                    const _EmptyAddressCard()
                  else
                    for (final address in visibleAddresses)
                      _AddressChoiceTile(
                        address: address,
                        selected: _selectedAddress?.id == address.id,
                        disabled: _isAddressDisabled(address),
                        showDefaultBadge: _isDefaultAddress(address),
                        onSelected: () => _selectAddress(address),
                        onEdit: () => _editAddress(address),
                      ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _addNewAddress,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.scaffoldBackgroundColor,
                      foregroundColor: AppColors.primaryColor,
                      side: const BorderSide(color: AppColors.primaryColor),
                    ),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('Add new address'),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    color: Colors.white,
                    child: ElevatedButton(
                      onPressed: canContinue ? _continueToCart : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryColor,
                        foregroundColor: AppColors.scaffoldBackgroundColor,
                        disabledBackgroundColor: const Color(0xFFF2F2F2),
                        disabledForegroundColor: Colors.grey,
                      ),
                      child:
                          Text(_isSelectionMode ? 'Use Address' : 'Continue'),
                    ),
                  ),
                ],
              ],
            ),
          )),
    );
  }

  List<UserAddress> _orderedAddressesForSelection() {
    if (!_isSelectionMode) return _addresses;

    UserAddress? defaultAddress;
    for (final address in _addresses) {
      if (_isDefaultAddress(address)) {
        defaultAddress = address;
        break;
      }
    }

    if (defaultAddress == null) return _addresses;

    final defaultAddressId = defaultAddress.id;

    return [
      defaultAddress,
      ..._addresses.where((address) => address.id != defaultAddressId),
    ];
  }

  bool _isDefaultAddress(UserAddress address) {
    return address.isPrimary == true;
  }

  bool _isAddressDisabled(UserAddress address) {
    return _isSelectionMode && _isDefaultAddress(address);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AddressChoiceTile extends StatelessWidget {
  const _AddressChoiceTile({
    required this.address,
    required this.selected,
    required this.disabled,
    required this.showDefaultBadge,
    required this.onSelected,
    required this.onEdit,
  });

  final UserAddress address;
  final bool selected;
  final bool disabled;
  final bool showDefaultBadge;
  final VoidCallback onSelected;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      child: CheckboxListTile(
        value: selected,
        onChanged: disabled ? null : (_) => onSelected(),
        secondary: IconButton(
          tooltip: 'Edit address',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
          color: AppColors.primaryGreenColor,
        ),
        title: Row(
          children: [
            Expanded(child: Text(address.fullName)),
            if (showDefaultBadge)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.greyWhiteColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Default',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(address.summary),
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }
}

class _EmptyAddressCard extends StatelessWidget {
  const _EmptyAddressCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      color: AppColors.scaffoldBackgroundColor,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFF2F2F2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.home_outlined,
              size: 32,
              color: AppColors.primaryColor,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No saved addresses yet.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.primaryColor),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      color: Colors.white,
      alignment: Alignment.center,
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
