import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:location/location.dart' as location_package;
import 'package:yi_app/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeScreenAppBar extends StatelessWidget {
  const HomeScreenAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Container(
        height: 108,
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Row(
          children: [
            const Expanded(child: _HomeHeaderCopy()),
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.greyWhiteColor,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Icon(
                  Icons.person_outline,
                  color: Theme.of(context).iconTheme.color,
                ),
              ),
              onPressed: () {
                Navigator.of(context).pushNamed('/profile');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHeaderCopy extends StatefulWidget {
  const _HomeHeaderCopy();

  @override
  State<_HomeHeaderCopy> createState() => _HomeHeaderCopyState();
}

class _HomeHeaderCopyState extends State<_HomeHeaderCopy> {
  String _locationTitle = 'Fetching your location...';
  String _locationSubtitle = 'Fresh groceries delivered fast';
  bool _isLoadingLocation = true;

  @override
  void initState() {
    super.initState();
    _detectCurrentLocation();
  }

  Future<void> _detectCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
      _locationTitle = 'Fetching your location...';
      _locationSubtitle = 'Fresh groceries delivered fast';
    });

    try {
      final location = location_package.Location();
      var serviceEnabled = await location.serviceEnabled();
      if (!serviceEnabled) {
        serviceEnabled = await location.requestService();
        if (!serviceEnabled) {
          _setLocationMessage(
            title: 'Turn on device location',
            subtitle: 'Tap to try again after enabling GPS',
          );
          return;
        }
      }

      var permission = await location.hasPermission();
      if (permission == location_package.PermissionStatus.denied) {
        permission = await location.requestPermission();
      }

      if (permission == location_package.PermissionStatus.denied) {
        _setLocationMessage(
          title: 'Location permission needed',
          subtitle: 'Tap to allow current location',
        );
        return;
      }

      if (permission == location_package.PermissionStatus.deniedForever) {
        _setLocationMessage(
          title: 'Location permission blocked',
          subtitle: 'Enable it from app settings',
        );
        return;
      }

      await location.changeSettings(
        accuracy: location_package.LocationAccuracy.high,
      );
      final position = await location.getLocation();
      final latitude = position.latitude;
      final longitude = position.longitude;

      debugPrint('Latitude: $latitude');
      debugPrint('Longitude: $longitude');

      if (latitude == null || longitude == null) {
        _setLocationMessage(
          title: 'Select your delivery address',
          subtitle: 'Tap to detect your current location',
        );
        return;
      }

      final placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isEmpty) {
        _setLocationMessage(
          title: 'Current location detected',
          subtitle: 'Fresh groceries delivered fast',
        );
        return;
      }

      final place = placemarks.first;
      final title = _joinParts([
        place.subLocality,
        place.locality,
      ]);
      final subtitle = _joinParts([
        place.street,
        place.administrativeArea,
        place.postalCode,
      ]);

      _setLocationMessage(
        title: title.isEmpty ? 'Current location detected' : title,
        subtitle:
            subtitle.isEmpty ? 'Fresh groceries delivered fast' : subtitle,
      );
    } catch (_) {
      _setLocationMessage(
        title: 'Select your delivery address',
        subtitle: 'Tap to detect your current location',
      );
    }
  }

  void _setLocationMessage({
    required String title,
    required String subtitle,
  }) {
    if (!mounted) return;
    setState(() {
      _locationTitle = title;
      _locationSubtitle = subtitle;
      _isLoadingLocation = false;
    });
  }

  String _joinParts(List<String?> parts) {
    return parts
        .where((part) => part != null && part.trim().isNotEmpty)
        .map((part) => part!.trim())
        .toSet()
        .join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _HomeAppLogo(),
        const SizedBox(height: 3),
        InkWell(
          onTap: _isLoadingLocation ? null : _detectCurrentLocation,
          borderRadius: BorderRadius.circular(6),
          child: Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColors.accentColor,
                size: 18,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _locationTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              if (_isLoadingLocation)
                const SizedBox(
                  height: 14,
                  width: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.accentColor,
                  ),
                )
              else
                const Icon(
                  Icons.keyboard_arrow_down,
                  color: Colors.black54,
                  size: 18,
                ),
            ],
          ),
        ),
        Text(
          _locationSubtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.black54, fontSize: 13),
        ),
      ],
    );
  }
}

class _HomeAppLogo extends StatelessWidget {
  const _HomeAppLogo();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Yï',
      style: GoogleFonts.spaceMono(
        fontSize: 27,
        fontWeight: FontWeight.w600,
        color: Colors.black,
        height: 0.9,
      ),
    );
  }
}
