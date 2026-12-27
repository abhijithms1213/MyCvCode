/// Explicit `% H: Title` headings, preserving their source offsets.
List<({String title, int offset})> latexCommentSections(String source) {
  final sections = <({String title, int offset})>[];
  final comments = RegExp(r'^[\t ]*%[\t ]*H:[\t ]*([^\r\n]*)', multiLine: true);
  for (final match in comments.allMatches(source)) {
    final title = match.group(1)!.trim();
    if (title.isEmpty) {
      continue;
    }
    sections.add((title: title, offset: match.start));
  }
  return sections;
}
