import 'package:flutter/material.dart';
import 'package:yi_app/UI/Widgets/Organisms/home_screen_category_builder.dart';

class AllCategoriesScreen extends StatelessWidget {
  const AllCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: const CustomScrollView(
        physics: BouncingScrollPhysics(),
        slivers: [HomeScreenCateogoryWidget()],
      ),
    );
  }
}
