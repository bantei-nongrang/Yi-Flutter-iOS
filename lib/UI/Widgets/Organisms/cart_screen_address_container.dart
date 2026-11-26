import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/user_address.dart';

class CartScreenAddressContainer extends StatelessWidget {
  const CartScreenAddressContainer({
    super.key,
    this.address,
    this.onChange,
  });

  final UserAddress? address;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final currentAddress = address;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20.0),
          topRight: Radius.circular(20.0),
        ),
      ),
      width: MediaQuery.of(context).size.width,
      height: 70,
      child: Center(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    Icons.home_filled,
                    color: Colors.black,
                  ),
                  const SizedBox(
                    width: 15,
                  ),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        currentAddress == null
                            ? 'Select delivery address'
                            : 'Delivering to ${currentAddress.fullName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        currentAddress?.summary ??
                            'Tap to choose from saved addresses',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w300),
                      ),
                    ],
                  ))
                ],
              ),
            ),
            GestureDetector(
              onTap: onChange ??
                  () => Navigator.of(context).pushNamed('/user/address'),
              child: Text(
                currentAddress == null ? 'Add' : 'Change',
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}
