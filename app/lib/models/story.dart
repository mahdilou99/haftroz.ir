class Story {
  final String id;
  final String title;
  final String categoryId;
  final String content;
  final String? imageUrl;

  const Story({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.content,
    this.imageUrl,
  });

  bool get hasContent => content.trim().isNotEmpty;

  Story copyWith({
    String? id,
    String? title,
    String? categoryId,
    String? content,
    String? imageUrl,
  }) {
    return Story(
      id: id ?? this.id,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }

  factory Story.fromJson(Map<String, dynamic> json) {
    return Story(
      id: json['id'].toString(),
      title: (json['title'] ?? '').toString(),
      categoryId: (json['categoryId'] ?? json['category_name'] ?? 'c1').toString(),
      content: (json['content'] ?? json['content_text'] ?? '').toString(),
      imageUrl: json['image_url']?.toString(),
    );
  }

  Map<String, dynamic> toListJson() => {
        'id': id,
        'title': title,
        'categoryId': categoryId,
        'image_url': imageUrl,
      };
}
