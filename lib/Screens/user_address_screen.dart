import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geocoding/geocoding.dart';
import 'package:location/location.dart' as location_package;
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Services/address_lookup_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/address_autocomplete_field.dart';
import 'package:yi_app/Services/address_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/address_visibility_store.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/app_colors.dart';

import '../UI/Widgets/Atoms/card_add_address.dart';
import '../UI/Widgets/Atoms/card_address_screen.dart';

class UserAddressScreen extends StatefulWidget {
  const UserAddressScreen({super.key, this.initialAddress});

  final UserAddress? initialAddress;

  @override
  State<UserAddressScreen> createState() => _UserAddressScreenState();
}

class _UserAddressScreenState extends State<UserAddressScreen> {
  final AddressApiService _addressApiService = AddressApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final _formKey = GlobalKey<FormState>();
  final _lookupService = AddressLookupService();
  final _cityController = TextEditingController();
  DeliveryEligibility? _eligibility;
  String? _deliveryError;
  bool _checkingDelivery = false;
  int _locationRevision = 0;
  int _formRevision = 0;

  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _houseController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _landmarkController = TextEditingController();
  final _localityController = TextEditingController();
  final _districtController = TextEditingController();
  final _stateController = TextEditingController();
  final _countryController = TextEditingController();
  final _pinCodeController = TextEditingController();
  double? _latitude;
  double? _longitude;

  bool _isAddressFormVisible = false;
  bool _isDetectingLocation = false;
  bool _isLoadingAddresses = true;
  bool _isSavingAddress = false;
  final List<UserAddress> _addresses = [];
  UserAddress? _editingAddress;

  @override
  void initState() {
    super.initState();
    final initialAddress = widget.initialAddress;
    if (initialAddress != null) {
      _editingAddress = initialAddress;
      _fillAddressForm(initialAddress);
      _isAddressFormVisible = true;
    }
    _loadAddresses();
  }

  @override
  void dispose() {
    _cityController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _houseController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _landmarkController.dispose();
    _localityController.dispose();
    _districtController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    _pinCodeController.dispose();
    super.dispose();
  }

  void _invalidateLocation() {
    _locationRevision++;
    setState(() {
      _latitude = null;
      _longitude = null;
      _eligibility = null;
      _deliveryError = null;
      _checkingDelivery = false;
    });
  }

  void _selectPlace(AddressPlace place) {
    _invalidateLocation();
    setState(() {
      _latitude = place.latitude;
      _longitude = place.longitude;
      _addressLine1Controller.text = place.street;
      _localityController.text = place.locality;
      _cityController.text = place.city;
      _districtController.text = place.district;
      _stateController.text = place.state;
      _countryController.text = place.country;
      _pinCodeController.text = place.pinCode;
    });
    _checkDelivery();
  }

  Future<bool> _checkDelivery() async {
    if (!AddressLookupService.enabled) return true;
    final revision = ++_locationRevision;
    setState(() {
      _checkingDelivery = true;
      _eligibility = null;
      _deliveryError = null;
    });
    try {
      var latitude = _latitude;
      var longitude = _longitude;
      if (latitude == null || longitude == null) {
        final coordinates = await _resolveCoordinatesFromAddress();
        if (!mounted || revision != _locationRevision) return false;
        if (coordinates == null) {
          throw StateError(
              'Select an address suggestion, use current location, or add more address details.');
        }
        latitude = coordinates.latitude;
        longitude = coordinates.longitude;
      }
      final result = await _lookupService.check(latitude, longitude);
      if (!mounted || revision != _locationRevision) return false;
      setState(() {
        _latitude = latitude;
        _longitude = longitude;
        _eligibility = result;
      });
      return result.deliverable;
    } catch (error) {
      if (mounted && revision == _locationRevision) {
        setState(() => _deliveryError = AddressLookupService.messageFor(error));
      }
      return false;
    } finally {
      if (mounted && revision == _locationRevision) {
        setState(() => _checkingDelivery = false);
      }
    }
  }

  Future<void> _useCurrentLocation() async {
    FocusScope.of(context).unfocus();
    _invalidateLocation();

    setState(() {
      _isDetectingLocation = true;
    });

    try {
      final location = location_package.Location();
      var serviceEnabled = await location.serviceEnabled();
      if (!serviceEnabled) {
        serviceEnabled = await location.requestService();
        if (!serviceEnabled) {
          _showMessage('Please turn on device location to autofill address.');
          return;
        }
      }

      var permission = await location.hasPermission();
      if (permission == location_package.PermissionStatus.denied) {
        permission = await location.requestPermission();
      }

      if (permission == location_package.PermissionStatus.denied) {
        _showMessage('Location permission is needed to autofill address.');
        return;
      }

      if (permission == location_package.PermissionStatus.deniedForever) {
        _showMessage(
            'Location permission is blocked. Enable it from settings.');
        return;
      }

      await location.changeSettings(
        accuracy: location_package.LocationAccuracy.high,
      );
      final position = await location.getLocation();
      if (!mounted) return;
      final latitude = position.latitude;
      final longitude = position.longitude;

      if (latitude == null || longitude == null) {
        _showMessage('Could not detect your current coordinates.');
        return;
      }

      // Keep the GPS fix even when the address lookup is unavailable.
      _latitude = latitude;
      _longitude = longitude;
      final placemarks = await placemarkFromCoordinates(latitude, longitude);
      if (!mounted) return;
      if (placemarks.isEmpty) {
        _latitude = latitude;
        _longitude = longitude;
        _showMessage(
            'Coordinates detected, but address details were not found.');
        return;
      }

      final place = placemarks.first;
      _localityController.text = _firstFilled([
        place.subLocality,
        place.locality,
      ]);
      _cityController.text = place.locality?.trim() ?? '';
      _districtController.text = _firstFilled([
        place.subAdministrativeArea,
        place.locality,
      ]);
      _stateController.text = place.administrativeArea?.trim() ?? '';
      _countryController.text = place.country?.trim() ?? '';
      _pinCodeController.text = place.postalCode?.trim() ?? '';
      _latitude = latitude;
      _longitude = longitude;

      if (_addressLine1Controller.text.trim().isEmpty) {
        _addressLine1Controller.text = _joinParts([
          place.street,
          place.thoroughfare,
        ]);
      }

      _showMessage('Current location added. Please review before saving.');
    } catch (exception) {
      debugPrint('Address location autofill failed: $exception');
      _showMessage(_latitude != null && _longitude != null
          ? 'Location detected. Please enter the address details manually.'
          : 'Could not detect your location. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isDetectingLocation = false;
        });
        if (_latitude != null && _longitude != null) await _checkDelivery();
      }
    }
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoadingAddresses = true;
    });

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        _showMessage('Please login again to load addresses.');
        return;
      }

      final addresses = await _addressApiService.fetchAddresses(
        sanctumToken: sanctumToken,
      );

      if (!mounted) return;
      setState(() {
        _addresses
          ..clear()
          ..addAll(
            addresses.where(
              (address) => !AddressVisibilityStore.instance.isHidden(
                address.id,
              ),
            ),
          );
      });
    } on DioException catch (exception) {
      debugPrint('Address load failed: ${exception.response?.data}');
      _showMessage('Could not load saved addresses.');
    } catch (exception) {
      debugPrint('Address load failed: $exception');
      _showMessage('Could not load saved addresses.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingAddresses = false;
        });
      }
    }
  }

  Future<void> _saveAddress() async {
    if (_isSavingAddress || _isDetectingLocation) return;
    if (AddressLookupService.enabled &&
        (_checkingDelivery || _eligibility?.deliverable != true)) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSavingAddress = true;
    });

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        _showMessage('Please login again to save address.');
        return;
      }

      // Recheck before saving; the addresses API must enforce this again.
      if (!await _checkDelivery() || !mounted) return;

      if (_latitude == null || _longitude == null) {
        final coordinates = await _resolveCoordinatesFromAddress();
        if (coordinates == null) {
          _showMessage(
            'Could not find latitude and longitude for this address. '
            'Please use current location or add more address details.',
          );
          return;
        }
        _latitude = coordinates.latitude;
        _longitude = coordinates.longitude;
      }

      final address = _buildAddressFromForm();
      final savedAddress = _editingAddress == null
          ? await _addressApiService.createAddress(
              sanctumToken: sanctumToken,
              address: address,
            )
          : await _addressApiService.updateAddress(
              sanctumToken: sanctumToken,
              address: address,
            );

      if (!mounted) return;
      setState(() {
        final savedIndex = _addresses.indexWhere(
          (item) => item.id == savedAddress.id,
        );
        if (savedIndex == -1) {
          _addresses.insert(0, savedAddress);
        } else {
          _addresses[savedIndex] = savedAddress;
        }
        _editingAddress = null;
        _isAddressFormVisible = false;
      });
      _clearAddressForm();
      _showMessage('Address saved.');
      if (widget.initialAddress != null && mounted) {
        Navigator.of(context).pop(savedAddress);
      }
    } on DioException catch (exception) {
      debugPrint('Address save failed: ${exception.response?.data}');
      _showMessage(
        _apiErrorMessage(exception.response?.data) ??
            'Could not save address. Please check your connection and try again.',
      );
    } catch (exception) {
      debugPrint('Address save failed: $exception');
      _showMessage('Could not save address.');
    } finally {
      if (mounted) {
        setState(() {
          _isSavingAddress = false;
        });
      }
    }
  }

  Future<({double latitude, double longitude})?>
      _resolveCoordinatesFromAddress() async {
    final searchAddress = _composeSearchAddress();
    if (searchAddress.isEmpty) return null;

    try {
      final locations = await locationFromAddress(searchAddress);
      if (locations.isEmpty) return null;

      final location = locations.first;
      return (
        latitude: location.latitude,
        longitude: location.longitude,
      );
    } catch (exception) {
      debugPrint('Address geocoding failed: $exception');
      return null;
    }
  }

  String _composeSearchAddress() {
    return [
      _addressLine1Controller.text.trim(),
      _addressLine2Controller.text.trim(),
      _landmarkController.text.trim(),
      _localityController.text.trim(),
      _cityController.text.trim(),
      _districtController.text.trim(),
      _stateController.text.trim(),
      _countryController.text.trim(),
      _pinCodeController.text.trim(),
    ].where((part) => part.isNotEmpty).join(', ');
  }

  void _editAddress(UserAddress address) {
    if (_isSavingAddress || _isDetectingLocation) return;
    _locationRevision++;
    _formRevision++;
    _eligibility = null;
    _deliveryError = null;
    _fillAddressForm(address);
    setState(() {
      _editingAddress = address;
      _isAddressFormVisible = true;
    });
    _checkDelivery();
  }

  Future<void> _deleteAddress(UserAddress address) async {
    if (_isSavingAddress || _isDetectingLocation) return;
    final addressId = address.id;
    if (addressId == null) {
      _showMessage('This address cannot be deleted because it has no id.');
      return;
    }

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        _showMessage('Please login again to delete address.');
        return;
      }

      if (address.isActive == true) {
        AddressVisibilityStore.instance.hide(addressId);
        setState(() {
          _addresses.removeWhere((item) => item.id == addressId);
        });
        return;
      }

      AddressVisibilityStore.instance.show(addressId);
      await _addressApiService.deleteAddress(
        sanctumToken: sanctumToken,
        addressId: addressId,
      );

      if (!mounted) return;
      setState(() {
        if (_editingAddress?.id == addressId) {
          _editingAddress = null;
          _isAddressFormVisible = false;
          _clearAddressForm();
        }
      });
      await _loadAddresses();
      _showMessage('Address deleted.');
    } on DioException catch (exception) {
      debugPrint(
        'Address delete failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      _showMessage(
        _apiErrorMessage(exception.response?.data) ??
            'Could not delete address.',
      );
    } catch (exception) {
      debugPrint('Address delete failed: $exception');
      _showMessage('Could not delete address.');
    }
  }

  void _clearAddressForm() {
    _locationRevision++;
    _formRevision++;
    _eligibility = null;
    _deliveryError = null;
    _checkingDelivery = false;
    _cityController.clear();
    _fullNameController.clear();
    _phoneController.clear();
    _houseController.clear();
    _addressLine1Controller.clear();
    _addressLine2Controller.clear();
    _landmarkController.clear();
    _localityController.clear();
    _districtController.clear();
    _stateController.clear();
    _countryController.clear();
    _pinCodeController.clear();
    _latitude = null;
    _longitude = null;
  }

  UserAddress _buildAddressFromForm() {
    return UserAddress(
      id: _editingAddress?.id,
      fullName: _fullNameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      houseFlatNo: _houseController.text.trim(),
      addressLine1: _addressLine1Controller.text.trim(),
      addressLine2: _addressLine2Controller.text.trim(),
      landmark: _landmarkController.text.trim(),
      locality: _localityController.text.trim(),
      city: _cityController.text.trim(),
      district: _districtController.text.trim(),
      state: _stateController.text.trim(),
      country: _countryController.text.trim(),
      pinCode: _pinCodeController.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      isActive: _editingAddress?.isActive,
      isPrimary: _editingAddress?.isPrimary,
    );
  }

  void _fillAddressForm(UserAddress address) {
    _fullNameController.text = address.fullName;
    _phoneController.text = address.phoneNumber;
    _houseController.text = address.houseFlatNo;
    _addressLine1Controller.text = address.addressLine1;
    _addressLine2Controller.text = address.addressLine2;
    _landmarkController.text = address.landmark;
    _localityController.text = address.locality;
    _cityController.text = address.city;
    _districtController.text = address.district;
    _stateController.text = address.state;
    _countryController.text = address.country;
    _pinCodeController.text = address.pinCode;
    _latitude = address.latitude;
    _longitude = address.longitude;
  }

  String _firstFilled(List<String?> parts) {
    for (final part in parts) {
      final value = part?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return '';
  }

  String _joinParts(List<String?> parts) {
    return parts
        .where((part) => part != null && part.trim().isNotEmpty)
        .map((part) => part!.trim())
        .toSet()
        .join(', ');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String? _apiErrorMessage(dynamic responseData) {
    if (responseData is! Map) return null;

    final message = responseData['message']?.toString();
    final errors = responseData['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final firstError = errors.values.first;
      if (firstError is List && firstError.isNotEmpty) {
        return firstError.first.toString();
      }
      return firstError.toString();
    }

    return message;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('My Addresses'),
      ),
      body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AddNewAddressCard(
                  onTap: () {
                    if (_isSavingAddress || _isDetectingLocation) return;
                    setState(() {
                      if (_isAddressFormVisible && _editingAddress == null) {
                        _isAddressFormVisible = false;
                      } else {
                        _editingAddress = null;
                        _clearAddressForm();
                        _isAddressFormVisible = true;
                      }
                    });
                  },
                ),
                if (_isAddressFormVisible) _buildAddressForm(),
                if (_isLoadingAddresses)
                  const AddressLoadingList()
                else
                  for (final address in _addresses)
                    AddressCard(
                      address: address.summary,
                      onEdit: () => _editAddress(address),
                      onDelete: () => _deleteAddress(address),
                    ),
              ],
            ),
          )),
    );
  }

  Widget _buildAddressForm() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (AddressLookupService.enabled)
              AddressAutocompleteField(
                key: ValueKey(_formRevision),
                service: _lookupService,
                enabled: !_isSavingAddress && !_isDetectingLocation,
                onChanged: _invalidateLocation,
                onSelected: _selectPlace,
              ),
            _buildTextField(
              controller: _fullNameController,
              label: 'Full Name *',
              validator: _requiredValidator,
            ),
            _buildTextField(
              controller: _phoneController,
              label: 'Phone Number *',
              keyboardType: TextInputType.phone,
              validator: _requiredValidator,
            ),
            _buildTextField(
              controller: _houseController,
              label: 'House / Flat No *',
              validator: _requiredValidator,
            ),
            _buildTextField(
              controller: _addressLine1Controller,
              label: 'Address Line 1 *',
              validator: _requiredValidator,
            ),
            _buildTextField(
              controller: _addressLine2Controller,
              label: 'Building name / Address Line 2',
            ),
            _buildTextField(
              controller: _landmarkController,
              label: 'Landmark',
            ),
            _buildTextField(
              controller: _localityController,
              label: 'Locality *',
              validator: _requiredValidator,
            ),
            if (AddressLookupService.enabled)
              _buildTextField(
                controller: _cityController,
                label: 'City',
              ),
            _buildTextField(
              controller: _districtController,
              label: 'District *',
              validator: _requiredValidator,
            ),
            _buildTextField(
              controller: _stateController,
              label: 'State *',
              validator: _requiredValidator,
            ),
            _buildTextField(
              controller: _countryController,
              label: 'Country',
            ),
            _buildTextField(
              controller: _pinCodeController,
              label: 'PIN Code *',
              keyboardType: TextInputType.number,
              validator: _requiredValidator,
            ),
            OutlinedButton.icon(
              onPressed: _isDetectingLocation || _isSavingAddress
                  ? null
                  : _useCurrentLocation,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black,
                side: const BorderSide(color: Colors.black),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: _isDetectingLocation
                  ? const AppInlineLoader(size: 18)
                  : const Icon(Icons.my_location_outlined),
              label: Text(
                _isDetectingLocation
                    ? 'Detecting location...'
                    : 'Use Current Location',
              ),
            ),
            const SizedBox(height: 8),
            if (AddressLookupService.enabled) _buildDeliveryStatus(),
            ElevatedButton(
              onPressed: _isSavingAddress ||
                      _isDetectingLocation ||
                      _checkingDelivery ||
                      (AddressLookupService.enabled &&
                          _eligibility?.deliverable != true)
                  ? null
                  : _saveAddress,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
              ),
              child: Text(
                _isSavingAddress
                    ? 'Saving...'
                    : (_editingAddress == null
                        ? 'Save Address'
                        : 'Update Address'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        enabled: !_isSavingAddress && !_isDetectingLocation,
        onChanged: (_) {
          if (controller == _addressLine1Controller ||
              controller == _localityController ||
              controller == _cityController ||
              controller == _districtController ||
              controller == _stateController ||
              controller == _countryController ||
              controller == _pinCodeController) {
            _invalidateLocation();
            setState(() => _formRevision++);
          }
        },
        keyboardType: keyboardType,
        validator: validator,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.greyWhiteColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Colors.black),
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryStatus() {
    final colors = Theme.of(context).colorScheme;
    final allowed = _eligibility?.deliverable;
    final message = _checkingDelivery
        ? 'Checking delivery availability...'
        : allowed == false
            ? DeliveryEligibility.outsideMessage
            : allowed == true
                ? 'Delivery is available at this address.'
                : _deliveryError ??
                    'Choose a location to check delivery within 15 km.';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: allowed == false || _deliveryError != null
            ? colors.errorContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (_checkingDelivery)
            const AppInlineLoader(size: 18)
          else
            Icon(
                allowed == true
                    ? Icons.check_circle_outline
                    : Icons.location_on_outlined,
                size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ]),
        if (!_checkingDelivery && allowed != true)
          TextButton(
            onPressed: _isSavingAddress || _isDetectingLocation
                ? null
                : _checkDelivery,
            child: Text(_deliveryError != null
                ? 'Retry delivery check'
                : 'Check delivery'),
          ),
      ]),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Required';
    }
    return null;
  }
}
