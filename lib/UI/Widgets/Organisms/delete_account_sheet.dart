import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/address_visibility_store.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/notification_service.dart';

class DeleteAccountSheet extends StatefulWidget {
  const DeleteAccountSheet({
    super.key,
    required this.authApiService,
    required this.tokenStorage,
    required this.cart,
  });

  final AuthApiService authApiService;
  final AuthTokenStorage tokenStorage;
  final CartProvider cart;

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  bool _busy = false;
  bool _deleted = false;
  String? _error;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_deleted) {
        final token = await widget.tokenStorage.readSanctumToken();
        if (token == null || token.isEmpty) {
          throw StateError('Please log in again before deleting your account.');
        }
        await widget.authApiService.deleteAccount(sanctumToken: token);
        _deleted = true;
      }
      // Attempt every cleanup even if another fails. Retry only cleanup after
      // a confirmed deletion; never issue a second deletion request for that account.
      AddressVisibilityStore.instance.clear();
      widget.cart.clear();
      await Future.wait<void>([
        widget.tokenStorage.deleteSanctumToken(),
        FirebaseAuth.instance.signOut(),
        NotificationService.instance.handleAccountDeletion(),
        widget.cart.waitForServerMutations().then((_) => widget.cart.clear()),
      ]);
      if (!mounted) return;
      // Profile, wishlist, addresses and orders are route-owned state. Removing
      // every authenticated route disposes those caches as well.
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _deleted
            ? 'Your account was deleted, but device cleanup could not finish. Please retry.'
            : _deletionError(error);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _deletionError(Object error) {
    if (error is StateError) return error.message;
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 401:
          return 'Your session has expired. Please log in again to delete your account.';
        case 404:
          return 'The account deletion service was not found. Please contact support.';
        case 405:
          return 'The account deletion service rejected the request method. Please contact support.';
        case 422:
          return 'The server could not validate account deletion. Please contact support.';
        case 500:
          return 'The server could not complete account deletion. Please try again later.';
        case 403:
          return 'Account deletion is not permitted. Please contact support.';
      }
      if (error.response == null) {
        return 'Could not confirm deletion. Check your connection and try again.';
      }
    }
    return 'Unable to delete your account. Please try again later.';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy && !_deleted,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: Color(0xffffeeee),
                  child: Icon(Icons.delete_outline_rounded,
                      color: Colors.red, size: 30),
                ),
              ),
              const SizedBox(height: 20),
              Text(_deleted ? 'Account deleted' : 'Delete your account?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              const Text(
                'Are you sure you want to permanently delete your Yï account? This action cannot be undone.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 15, color: Colors.black54, height: 1.5),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                    liveRegion: true,
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.red))),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : _confirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Deleting account',
                            color: Colors.white))
                    : Text(_deleted ? 'Retry cleanup' : 'Delete Account'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy || _deleted
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
