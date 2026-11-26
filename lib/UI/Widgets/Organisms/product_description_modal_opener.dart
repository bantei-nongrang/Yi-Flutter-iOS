import 'package:material_ui/material_ui.dart';

import '../Atoms/add_to_cart_button.dart';

Future<dynamic> openProductDescription(
  BuildContext context,
  int index, {
  String productName = 'Amul Milk',
  String? imageUrl,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    enableDrag: true,
    builder: (context1) {
      return SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10.0),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: _ProductDescriptionImage(
                            index: index,
                            imageUrl: imageUrl,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              productName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              "300gms",
                              maxLines: 1,
                              style: Theme.of(context).textTheme.displaySmall,
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "₹ 100",
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 14,
                                  ),
                                ),
                                buildAddToCartButton(
                                  productId: index + 1,
                                  productName: productName,
                                  price: '100',
                                  imageUrl: imageUrl,
                                  size: '300gms',
                                )
                              ],
                            )
                          ],
                        ),
                        const Text(
                          'Products Details',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const Text('Description unavailable'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ));
    },
  );
}

class _ProductDescriptionImage extends StatelessWidget {
  const _ProductDescriptionImage({
    required this.index,
    required this.imageUrl,
  });

  final int index;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return Image.asset('Assets/Products/${index + 1}.png');
    }

    return Image.network(
      url,
      height: 220,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return const SizedBox(
          height: 180,
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey,
            size: 48,
          ),
        );
      },
    );
  }
}
