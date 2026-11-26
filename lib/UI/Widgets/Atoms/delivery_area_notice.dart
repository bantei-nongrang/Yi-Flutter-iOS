import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/cart_summary_model.dart';

class DeliveryAreaNotice extends StatelessWidget {
  const DeliveryAreaNotice({
    super.key,
    required this.summary,
    required this.onChangeAddress,
  });

  final CartPriceSummaryModel? summary;
  final VoidCallback onChangeAddress;

  @override
  Widget build(BuildContext context) {
    final isOutside =
        summary?.hasValidDistance == true && !summary!.isWithinDeliveryArea;
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.location_off_outlined, color: colors.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isOutside
                      ? 'Not deliverable to this area'
                      : 'Unable to verify delivery availability',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isOutside
                ? 'We currently deliver within 15 km. Please choose another address within our delivery area.'
                : 'We could not check the distance for this address. Please retry or choose another address.',
            style: TextStyle(color: colors.onErrorContainer),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onChangeAddress,
            icon: const Icon(Icons.edit_location_alt_outlined),
            label: const Text('Change address'),
            style:
                TextButton.styleFrom(foregroundColor: colors.onErrorContainer),
          ),
        ],
      ),
    );
  }
}
