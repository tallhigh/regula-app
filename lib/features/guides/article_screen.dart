import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

/// Placeholder for `design/png/Article.png`.
class ArticleScreen extends StatelessWidget {
  const ArticleScreen({required this.article, super.key});

  /// The file name in `assets/guides`, without its ending.
  final String article;

  @override
  Widget build(BuildContext context) =>
      PlaceholderScreen.page(title: AppLocalizations.of(context).screenArticle);
}
