class PollOption {
  final String text;
  int votes;
  final List<String> voterIds;

  PollOption({
    required this.text,
    required this.votes,
    required this.voterIds,
  });

  factory PollOption.fromJson(Map<String, dynamic> json) {
    return PollOption(
      text: json['text'],
      votes: json['votes'],
      voterIds: List<String>.from(json['voters'].map((v) => v['userId'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'votes': votes,
      'voters': voterIds.map((id) => {'userId': id}).toList(),
    };
  }
}

class PollPost {
  final String postId;
  final List<PollOption> options;
  final int totalVotes;

  PollPost({
    required this.postId,
    required this.options,
    required this.totalVotes,
  });

  factory PollPost.fromJson(Map<String, dynamic> json) {
    return PollPost(
      postId: json['postId'],
      options: List<PollOption>.from(
        json['options'].map((x) => PollOption.fromJson(x))
      ),
      totalVotes: json['totalVotes'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'options': options.map((x) => x.toJson()).toList(),
      'totalVotes': totalVotes,
    };
  }
}