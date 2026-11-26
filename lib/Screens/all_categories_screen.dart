import 'package:material_ui/material_ui.dart';
import 'package:yi_app/UI/Widgets/Organisms/home_screen_category_builder.dart';
import 'package:yi_app/UI/Widgets/Atoms/scroll_to_top_button.dart';

class AllCategoriesScreen extends StatefulWidget {
  const AllCategoriesScreen({super.key});

  @override
  State<AllCategoriesScreen> createState() => _AllCategoriesScreenState();
}

class _AllCategoriesScreenState extends State<AllCategoriesScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: SafeArea(
          top: false,
          child: Stack(
            children: [
              CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                slivers: const [HomeScreenCateogoryWidget()],
              ),
              ScrollToTopButton(controller: _scrollController),
            ],
          )),
    );
  }
}
