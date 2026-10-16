import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Services/address_lookup_service.dart';

void main() {
  test('Only verified locations within 15 km are eligible', () {
    for (final distance in [0, 14.99, 15]) {
      expect(
          DeliveryEligibility.fromJson(
              {'deliverable': true, 'distance_km': distance}).deliverable,
          isTrue);
    }
    expect(
        DeliveryEligibility.fromJson(
            {'deliverable': true, 'distance_km': 15.001}).deliverable,
        isFalse);
    expect(
        DeliveryEligibility.fromJson({'deliverable': false, 'distance_km': 1})
            .deliverable,
        isFalse);
    for (final distance in [null, -1, 'NaN', 'Infinity']) {
      expect(
          () => DeliveryEligibility.fromJson(
              {'deliverable': true, 'distance_km': distance}),
          throwsFormatException);
    }
  });

  test(
      'Partial place details preserve coordinates and leave missing fields empty',
      () {
    final place = AddressPlace.fromJson(
        {'latitude': '25.56', 'longitude': 91.88, 'locality': 'Test area'});
    expect(place.latitude, 25.56);
    expect(place.locality, 'Test area');
    expect(place.street, isEmpty);
    expect(place.pinCode, isEmpty);
  });

  test('Place details reject missing and invalid coordinates', () {
    for (final latitude in [null, 'NaN', 91, -91]) {
      expect(
          () => AddressPlace.fromJson({'latitude': latitude, 'longitude': 0}),
          throwsFormatException);
    }
  });
}
