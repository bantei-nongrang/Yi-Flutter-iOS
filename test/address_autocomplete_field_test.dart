import 'dart:async';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Services/address_lookup_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/address_autocomplete_field.dart';

class FakeLookup extends AddressLookupService {
  final queries = <String>[];
  final results = <String, Completer<List<AddressSuggestion>>>{};
  String? searchSession;
  String? detailsSession;

  @override
  Future<List<AddressSuggestion>> search(String query, String sessionToken,
      {CancelToken? cancelToken}) {
    queries.add(query);
    searchSession = sessionToken;
    return (results[query] = Completer<List<AddressSuggestion>>()).future;
  }

  @override
  Future<AddressPlace> details(String id, String sessionToken) async {
    detailsSession = sessionToken;
    return AddressPlace.fromJson(
        {'latitude': 25.56, 'longitude': 91.88, 'street': 'Selected street'});
  }
}

void main() {
  Future<void> mount(WidgetTester tester, FakeLookup lookup,
          {ValueChanged<AddressPlace>? onSelected}) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: AddressAutocompleteField(
          service: lookup,
          onChanged: () {},
          onSelected: onSelected ?? (_) {},
        ))),
      ));

  testWidgets('Search debounces input and ignores stale responses',
      (tester) async {
    final lookup = FakeLookup();
    await mount(tester, lookup);
    await tester.enterText(find.byType(TextField), 'Mai');
    await tester.pump(const Duration(milliseconds: 200));
    expect(lookup.queries, isEmpty);
    await tester.enterText(find.byType(TextField), 'Main');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField), 'Market');
    await tester.pump(const Duration(milliseconds: 350));
    lookup.results['Market']!
        .complete([const AddressSuggestion(id: 'new', label: 'Market Street')]);
    await tester.pump();
    lookup.results['Main']!.complete(
        [const AddressSuggestion(id: 'old', label: 'Old Main Street')]);
    await tester.pump();
    expect(find.text('Market Street'), findsOneWidget);
    expect(find.text('Old Main Street'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Selection resolves coordinates using the search session',
      (tester) async {
    final lookup = FakeLookup();
    AddressPlace? selected;
    await mount(tester, lookup, onSelected: (place) => selected = place);
    await tester.enterText(find.byType(TextField), 'Main');
    await tester.pump(const Duration(milliseconds: 350));
    lookup.results['Main']!
        .complete([const AddressSuggestion(id: 'one', label: 'Main Street')]);
    await tester.pump();
    await tester.tap(find.text('Main Street'));
    await tester.pump();
    expect(selected?.latitude, 25.56);
    expect(selected?.street, 'Selected street');
    expect(lookup.detailsSession, lookup.searchSession);
    expect(lookup.searchSession?.length, 36);
  });

  testWidgets('Lookup errors are visible without losing typed input',
      (tester) async {
    final lookup = FakeLookup();
    await mount(tester, lookup);
    await tester.enterText(find.byType(TextField), 'Main');
    await tester.pump(const Duration(milliseconds: 350));
    lookup.results['Main']!.completeError(StateError('Please try again.'));
    await tester.pump();
    expect(find.text('Please try again.'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);
  });
}
