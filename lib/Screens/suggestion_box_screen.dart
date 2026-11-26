import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/suggestion_api_service.dart';
import 'package:yi_app/app_colors.dart';

class SuggestionBoxScreen extends StatefulWidget {
  const SuggestionBoxScreen({super.key});

  @override
  State<SuggestionBoxScreen> createState() => _SuggestionBoxScreenState();
}

class _SuggestionBoxScreenState extends State<SuggestionBoxScreen> {
  final _controller = TextEditingController();
  final _authTokenStorage = AuthTokenStorage();
  final _suggestionApiService = SuggestionApiService();
  bool _isSubmitting = false;
  bool _isSubmitted = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final description = _controller.text.trim();
    if (description.isEmpty || _isSubmitting) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);

    try {
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) {
        throw StateError('Please login to submit a suggestion.');
      }

      final response = await _suggestionApiService.submitSuggestion(
        sanctumToken: token,
        description: description,
      );
      final data = response.data;
      final isSuccessful = data['success'] != false;
      if (!isSuccessful) {
        throw StateError(
          data['message']?.toString() ?? 'Unable to submit.',
        );
      }

      if (!mounted) return;
      setState(() => _isSubmitted = true);
    } on DioException catch (error) {
      if (!mounted) return;
      _showError(_messageFor(error));
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted && !_isSubmitted) setState(() => _isSubmitting = false);
    }
  }

  String _messageFor(DioException error) {
    final response = error.response;
    if (response?.statusCode == 401) return 'Your session has expired. Please login again.';
    if (response?.statusCode == 422) {
      final data = response?.data;
      if (data is Map) {
        final errors = data['errors'];
        if (errors is Map && errors['description'] is List && (errors['description'] as List).isNotEmpty) {
          return (errors['description'] as List).first.toString();
        }
        return data['message']?.toString() ?? 'Please check your suggestion and try again.';
      }
    }
    if (error.type == DioExceptionType.connectionError || error.type == DioExceptionType.connectionTimeout) {
      return 'Check your internet connection and try again.';
    }
    return 'We could not submit your suggestion. Please try again.';
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(title: const Text('Suggestion Box')),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _isSubmitted ? _SuccessState(onBack: () => Navigator.of(context).pop()) : _SuggestionForm(
            controller: _controller,
            isSubmitting: _isSubmitting,
            onChanged: () => setState(() {}),
            onSubmit: _submit,
          ),
        ),
      ),
    );
  }
}

class _SuggestionForm extends StatelessWidget {
  const _SuggestionForm({required this.controller, required this.isSubmitting, required this.onChanged, required this.onSubmit});

  final TextEditingController controller;
  final bool isSubmitting;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final canSubmit = controller.text.trim().isNotEmpty && !isSubmitting;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("We'd love to hear from you!", style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('Share your ideas and help us make Shop Yi better.', style: TextStyle(fontSize: 15, height: 1.45, color: Colors.grey.shade700)),
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: TextField(
              controller: controller,
              onChanged: (_) => onChanged(),
              maxLength: 5000,
              minLines: 7,
              maxLines: 10,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Write your suggestion here...',
                border: InputBorder.none,
                counterText: '',
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 7, right: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('${controller.text.length}/5000', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: canSubmit ? onSubmit : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                disabledBackgroundColor: Colors.grey.shade300,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: isSubmitting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Submit Suggestion', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessState extends StatelessWidget {
  const _SuccessState({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: Color(0xffE8F6EE), shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, color: Color(0xff23815A), size: 38),
            ),
            const SizedBox(height: 18),
            const Text('Thank you for your suggestion!', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Your feedback helps us make Shop Yi better.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 24),
            OutlinedButton(onPressed: onBack, child: const Text('Back to Profile')),
          ],
        ),
      ),
    );
  }
}
