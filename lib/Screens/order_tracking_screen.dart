import 'package:dio/dio.dart';
import 'package:geocoding/geocoding.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/order_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/app_colors.dart';

class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({
    super.key,
    this.arguments,
  });

  final Object? arguments;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final OrderApiService _orderApiService = OrderApiService();
  final Map<String, String> _placeNameCache = {};
  late final int? _trackingId;
  late final bool _isOrderTracking;
  late final String _productName;
  late Future<OrderTrackingModel?> _trackingFuture;

  @override
  void initState() {
    super.initState();
    _trackingId = _extractTrackingId(widget.arguments);
    _isOrderTracking = _extractIsOrderTracking(widget.arguments);
    _productName = _extractProductName(widget.arguments);
    _trackingFuture = _resolveTracking();
  }

  int? _extractTrackingId(Object? arguments) {
    if (arguments is int) return arguments;
    if (arguments is String) return int.tryParse(arguments);
    if (arguments is Map) {
      final isOrderTracking = _extractIsOrderTracking(arguments);
      final raw = isOrderTracking
          ? arguments['order_id'] ??
              arguments['orderId'] ??
              arguments['id']
          : arguments['order_detail_id'] ??
              arguments['orderDetailId'] ??
              arguments['order_item_id'] ??
              arguments['orderItemId'] ??
              arguments['id'];
      return int.tryParse(raw?.toString() ?? '');
    }
    return null;
  }

  bool _extractIsOrderTracking(Object? arguments) {
    if (arguments is Map) {
      final rawType =
          arguments['tracking_type'] ?? arguments['trackingType'] ?? '';
      final trackingType = rawType.toString().trim().toLowerCase();
      if (trackingType == 'product' || trackingType == 'single') {
        return false;
      }
      if (trackingType == 'order' || trackingType == 'all') {
        return true;
      }

      final hasOrderId =
          arguments['order_id'] != null || arguments['orderId'] != null;
      final hasOrderDetailId = arguments['order_detail_id'] != null ||
          arguments['orderDetailId'] != null ||
          arguments['order_item_id'] != null ||
          arguments['orderItemId'] != null;
      if (hasOrderId && !hasOrderDetailId) return true;
      if (hasOrderDetailId && !hasOrderId) return false;
    }

    return true;
  }

  String _extractProductName(Object? arguments) {
    if (arguments is Map) {
      final raw = arguments['product_name'] ?? arguments['productName'];
      final text = raw?.toString().trim() ?? '';
      return text;
    }
    return '';
  }

  Future<OrderTrackingModel?> _resolveTracking() async {
    final trackingId = _trackingId;
    if (trackingId == null || trackingId <= 0) return null;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      throw StateError('Please login to track this order');
    }

    return _orderApiService.fetchOrderTracking(
      sanctumToken: sanctumToken,
      trackingId: trackingId,
      isOrderTracking: _isOrderTracking,
    );
  }

  void _retry() {
    setState(() {
      _trackingFuture = _resolveTracking();
    });
  }

  Future<String> _resolvePlaceName(OrderTrackingLocationModel location) async {
    final key = _locationKey(location);
    final cached = _placeNameCache[key];
    if (cached != null) return cached;

    try {
      final placemarks = await placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );
      final placemark = placemarks.isNotEmpty ? placemarks.first : null;
      final resolved = _formatPlaceName(placemark);
      _placeNameCache[key] = resolved;
      return resolved;
    } catch (_) {
      const fallback = 'Unknown area';
      _placeNameCache[key] = fallback;
      return fallback;
    }
  }

  Future<List<_TrackedLocationView>> _resolveLocationViews(
    List<OrderTrackingLocationModel> locations,
  ) async {
    final views = await Future.wait(
      locations.map((location) async {
        return _TrackedLocationView(
          location: location,
          placeName: await _resolvePlaceName(location),
        );
      }),
    );
    return views;
  }

  @override
  Widget build(BuildContext context) {
    final trackingId = _trackingId;
    final title = _productName.isEmpty ? 'Track Order' : _productName;

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.white,
        title: Text(title),
      ),
      body: SafeArea(
          top: false,
          child: trackingId == null || trackingId <= 0
              ? _buildEmptyState(
                  icon: Icons.location_off_outlined,
                  title: 'Tracking unavailable',
                  message: 'This order item does not have a tracking ID yet.',
                )
              : FutureBuilder<OrderTrackingModel?>(
                  future: _trackingFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const AppListLoading(showImage: false);
                    }

                    if (snapshot.hasError) {
                      final error = snapshot.error;
                      final message = error is DioException
                          ? error.response?.data?.toString() ??
                              'Failed to load tracking info'
                          : error.toString();

                      return _buildEmptyState(
                        icon: Icons.error_outline,
                        title: 'Could not load tracking',
                        message: message,
                        showRetry: true,
                      );
                    }

                    final tracking = snapshot.data;
                    if (tracking == null) {
                      return _buildEmptyState(
                        icon: Icons.local_shipping_outlined,
                        title: 'No tracking data',
                        message:
                            'We could not find any courier updates for this item yet.',
                        showRetry: true,
                      );
                    }

                    return FutureBuilder<List<_TrackedLocationView>>(
                      future: _resolveLocationViews(tracking.locations),
                      builder: (context, locationSnapshot) {
                        final locationViews = locationSnapshot.data ?? const [];

                        return RefreshIndicator(
                          onRefresh: () async {
                            _retry();
                            await _trackingFuture;
                          },
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                            children: [
                              _CourierCard(tracking: tracking),
                              const SizedBox(height: 12),
                              _MiniMapCard(
                                locations: locationViews,
                              ),
                              const SizedBox(height: 12),
                              _LatestLocationCard(
                                location: locationViews.isNotEmpty
                                    ? locationViews.last
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              _LocationsCard(locations: locationViews),
                            ],
                          ),
                        );
                      },
                    );
                  },
                )),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
    bool showRetry = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.black38),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
            if (showRetry) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _retry,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreenColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CourierCard extends StatelessWidget {
  const _CourierCard({required this.tracking});

  final OrderTrackingModel tracking;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Courier Details',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            tracking.courierName.isEmpty
                ? 'Courier name unavailable'
                : tracking.courierName,
          ),
          if (tracking.courierPhone.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(tracking.courierPhone),
          ],
        ],
      ),
    );
  }
}

class _MiniMapCard extends StatelessWidget {
  const _MiniMapCard({required this.locations});

  final List<_TrackedLocationView> locations;

  @override
  Widget build(BuildContext context) {
    final latest = locations.isNotEmpty ? locations.last : null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.map_outlined,
                size: 18,
                color: AppColors.primaryColor,
              ),
              SizedBox(width: 8),
              Text(
                'Live map preview',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Latest courier movement is highlighted in the map preview.',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFF7FAFC),
                      Colors.blueGrey.shade50,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(child: _MapBackdrop()),
                    if (latest != null)
                      Positioned(
                        left: 18,
                        right: 18,
                        top: 18,
                        bottom: 18,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Spacer(),
                            Align(
                              alignment: Alignment.centerRight,
                              child: _CourierPin(placeName: latest.placeName),
                            ),
                          ],
                        ),
                      )
                    else
                      Center(
                        child: Text(
                          'Waiting for live courier updates',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _MapLegendChip(
                icon: Icons.my_location,
                label: 'Latest position',
              ),
              _MapLegendChip(
                icon: Icons.route_outlined,
                label: 'Courier path',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapLegendChip extends StatelessWidget {
  const _MapLegendChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 14, color: AppColors.primaryColor),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      backgroundColor: AppColors.greyWhiteColor,
      side: BorderSide(color: Colors.grey.shade200),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _LatestLocationCard extends StatelessWidget {
  const _LatestLocationCard({required this.location});

  final _TrackedLocationView? location;

  @override
  Widget build(BuildContext context) {
    final currentLocation = location;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryGreenColor.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.my_location,
                size: 18,
                color: AppColors.primaryGreenColor,
              ),
              SizedBox(width: 8),
              Text(
                'Courier reached here',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (currentLocation == null)
            Text(
              'No live location has been received yet.',
              style: TextStyle(color: Colors.grey.shade700),
            )
          else ...[
            _LocationSummaryRow(
              label: 'Place',
              value: currentLocation.placeName,
            ),
            if (currentLocation.location.createdAt.isNotEmpty) ...[
              const SizedBox(height: 6),
              _LocationSummaryRow(
                label: 'Updated',
                value: currentLocation.location.createdAt,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _LocationsCard extends StatelessWidget {
  const _LocationsCard({required this.locations});

  final List<_TrackedLocationView> locations;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live Location History',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (locations.isEmpty)
            Text(
              'No location updates yet.',
              style: TextStyle(color: Colors.grey.shade700),
            )
          else
            Column(
              children: [
                for (var index = 0; index < locations.length; index++) ...[
                  _TimelineLocationTile(
                    location: locations[index],
                    isLatest: index == locations.length - 1,
                  ),
                  if (index != locations.length - 1)
                    Divider(color: Colors.grey.shade200, height: 18),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _LocationSummaryRow extends StatelessWidget {
  const _LocationSummaryRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _TimelineLocationTile extends StatelessWidget {
  const _TimelineLocationTile({
    required this.location,
    required this.isLatest,
  });

  final _TrackedLocationView location;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          child: Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isLatest
                      ? AppColors.primaryGreenColor
                      : AppColors.primaryColor,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 2,
                height: 34,
                color: Colors.grey.shade300,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            location.placeName,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isLatest ? Colors.black87 : Colors.black54,
            ),
          ),
        ),
      ],
    );
  }
}

String _locationKey(OrderTrackingLocationModel location) {
  return '${location.latitude.toStringAsFixed(5)}|${location.longitude.toStringAsFixed(5)}|${location.createdAt}';
}

String _formatPlaceName(Placemark? placemark) {
  if (placemark == null) return 'Unknown area';

  final parts = [
    placemark.subLocality,
    placemark.locality,
    placemark.administrativeArea,
  ].where((part) => part != null && part.trim().isNotEmpty).map((part) => part!.trim()).toList();

  if (parts.isNotEmpty) {
    return parts.take(2).join(', ');
  }

  final country = placemark.country?.trim() ?? '';
  if (country.isNotEmpty) return country;

  return 'Unknown area';
}

class _TrackedLocationView {
  const _TrackedLocationView({
    required this.location,
    required this.placeName,
  });

  final OrderTrackingLocationModel location;
  final String placeName;
}

class _MapBackdrop extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: -30,
          top: -20,
          child: _MapBlob(color: Colors.greenAccent.withValues(alpha: 0.14), size: 150),
        ),
        Positioned(
          right: -20,
          bottom: -30,
          child: _MapBlob(color: Colors.blueAccent.withValues(alpha: 0.10), size: 180),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: _MapRoadPainter(),
          ),
        ),
      ],
    );
  }
}

class _MapBlob extends StatelessWidget {
  const _MapBlob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _MapRoadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final centerPaint = Paint()
      ..color = Colors.grey.shade300.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final path1 = Path()
      ..moveTo(20, size.height * 0.75)
      ..quadraticBezierTo(size.width * 0.35, size.height * 0.55,
          size.width * 0.55, size.height * 0.62)
      ..quadraticBezierTo(size.width * 0.75, size.height * 0.68, size.width - 20, 40);
    final path2 = Path()
      ..moveTo(30, 40)
      ..quadraticBezierTo(size.width * 0.45, size.height * 0.25,
          size.width * 0.72, size.height * 0.32)
      ..quadraticBezierTo(size.width * 0.88, size.height * 0.38, size.width - 24, size.height * 0.18);

    canvas.drawPath(path1, roadPaint);
    canvas.drawPath(path2, roadPaint);
    canvas.drawPath(path1, centerPaint);
    canvas.drawPath(path2, centerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CourierPin extends StatelessWidget {
  const _CourierPin({required this.placeName});

  final String placeName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryGreenColor.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.delivery_dining,
                color: Color(0xFF15803D),
                size: 40,
              ),
              SizedBox(width: 6),
              Text(
                'Courier here',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            placeName,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
