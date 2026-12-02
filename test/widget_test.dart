import 'package:flutter_test/flutter_test.dart';
import 'package:zic_flutter/core/models/post.dart';
import 'package:zic_flutter/core/utils/format.dart';

void main() {
  test('timeAgo buckets', () {
    final now = DateTime.now();
    expect(timeAgo(now), 'now');
    expect(timeAgo(now.subtract(const Duration(minutes: 5))), '5m');
    expect(timeAgo(now.subtract(const Duration(hours: 3))), '3h');
    expect(timeAgo(now.subtract(const Duration(days: 2))), '2d');
  });

  test('Post.fromJson tolerates a minimal payload', () {
    final post = Post.fromJson({
      'id': 'p1',
      'type': 'poll',
      'poll': {
        'options': [
          {'text': 'a', 'votes': 1},
          {'text': 'b', 'votes': 3},
        ],
        'totalVotes': 4,
        'myVote': 1,
      },
      'createdAt': DateTime.now().toIso8601String(),
    });
    expect(post.type, PostType.poll);
    expect(post.poll!.share(1), 0.75);
    expect(post.author, isNull);
  });
}
