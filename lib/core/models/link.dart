class LinkPost {
  final String postId;
  final String url;

  LinkPost({
    required this.postId,
    required this.url
  });

  factory LinkPost.fromJson(Map<String, dynamic> json) {
    return LinkPost(
      postId: json['postId'],
      url: json['url'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'url': url,
    };
  }
}