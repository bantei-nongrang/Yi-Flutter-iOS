import 'package:material_ui/material_ui.dart';

class AppInfoScreen extends StatelessWidget {
  const AppInfoScreen({
    super.key,
    required this.title,
    required this.heading,
    required this.content,
  });

  final String title;
  final String heading;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 10,
            ),
            child: ListView(
              children: [
                Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  content,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          )),
    );
  }
}
