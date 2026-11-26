import 'dart:async';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Services/address_lookup_service.dart';

class AddressAutocompleteField extends StatefulWidget {
  const AddressAutocompleteField(
      {super.key,
      required this.service,
      required this.onSelected,
      required this.onChanged,
      this.enabled = true});
  final AddressLookupService service;
  final ValueChanged<AddressPlace> onSelected;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<AddressAutocompleteField> createState() =>
      _AddressAutocompleteFieldState();
}

class _AddressAutocompleteFieldState extends State<AddressAutocompleteField> {
  final _controller = TextEditingController();
  Timer? _debounce;
  CancelToken? _cancel;
  int _generation = 0;
  String? _session;
  String? _error;
  bool _loading = false;
  bool _searched = false;
  List<AddressSuggestion> _suggestions = [];

  String _newSession() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex =
        bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  void _changed(String value) {
    widget.onChanged();
    _debounce?.cancel();
    _cancel?.cancel();
    final generation = ++_generation;
    setState(() {
      _error = null;
      _suggestions = [];
      _searched = false;
      _loading = false;
    });
    if (value.trim().length < 3) return;
    _session ??= _newSession();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      final cancel = CancelToken();
      _cancel = cancel;
      setState(() => _loading = true);
      try {
        final results = await widget.service
            .search(value.trim(), _session!, cancelToken: cancel);
        if (!mounted || generation != _generation) return;
        setState(() {
          _suggestions = results;
          _searched = true;
        });
      } catch (error) {
        if (!mounted ||
            generation != _generation ||
            (error is DioException && CancelToken.isCancel(error))) {
          return;
        }
        setState(() => _error = AddressLookupService.messageFor(error));
      } finally {
        if (mounted && generation == _generation) {
          setState(() => _loading = false);
        }
      }
    });
  }

  Future<void> _select(AddressSuggestion suggestion) async {
    _debounce?.cancel();
    _cancel?.cancel();
    final generation = ++_generation;
    final session = _session ?? _newSession();
    _session = null;
    _controller.text = suggestion.label;
    setState(() {
      _loading = true;
      _suggestions = [];
      _searched = false;
      _error = null;
    });
    try {
      final place = await widget.service.details(suggestion.id, session);
      if (!mounted || generation != _generation) return;
      FocusScope.of(context).unfocus();
      widget.onSelected(place);
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = AddressLookupService.messageFor(error));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant AddressAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      _generation++;
      _debounce?.cancel();
      _cancel?.cancel();
      _loading = false;
      _suggestions = [];
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _cancel?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _controller,
        enabled: widget.enabled,
        onChanged: _changed,
        decoration: InputDecoration(
          labelText: 'Search your address',
          hintText: 'Street, area or building',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _loading
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2)))
              : null,
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      if (_suggestions.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(12)),
          constraints: const BoxConstraints(maxHeight: 260),
          child: ListView.separated(
            shrinkWrap: true,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: _suggestions.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final suggestion = _suggestions[index];
              return ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text(suggestion.label,
                      maxLines: 3, overflow: TextOverflow.ellipsis),
                  onTap: widget.enabled ? () => _select(suggestion) : null);
            },
          ),
        ),
      if (_error != null || (_searched && _suggestions.isEmpty))
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
                _error ??
                    'No matching addresses. Try a nearby street or enter your address below.',
                style: TextStyle(
                    color: _error == null
                        ? colors.onSurfaceVariant
                        : colors.error))),
      if (_suggestions.isNotEmpty)
        const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Google Maps', textAlign: TextAlign.end)),
      const SizedBox(height: 16),
    ]);
  }
}
