import 'package:dio/dio.dart';
import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_endpoint.dart';
import 'package:codegrove/data/api/flarum_page.dart';
import 'package:codegrove/data/api/flarum_query.dart';
import 'package:codegrove/data/model/posts.dart';

import 'api_parsing.dart';

enum PostSort { timeAscending, timeDescending, number }

class PostApi {
  PostApi(this.client);

  final FlarumApiClient client;

  Future<PostInfo?> getFirstPost(String discussionId) async {
    final data = await getPosts(
      discussionId: discussionId,
      limit: 1,
      sort: PostSort.number,
    );
    final values = data?.posts.values;
    return values == null || values.isEmpty ? null : values.first;
  }

  Future<Posts?> getPosts({
    required String discussionId,
    int offset = 0,
    int limit = 20,
    PostSort sort = PostSort.number,
  }) async {
    final query = FlarumQuery()
        .filter('discussion', discussionId)
        .sort(switch (sort) {
          PostSort.timeAscending => 'createdAt',
          PostSort.timeDescending => '-createdAt',
          PostSort.number => 'number',
        })
        .page(offset: offset, limit: limit)
        .include(['user'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields);
    final response = await client.get<Object?>(
      '/api/posts',
      query: query.build(),
    );
    return parsePosts(response.data);
  }

  Future<FlarumPage<PostInfo>?> listByDiscussion({
    required String discussionId,
    int offset = 0,
    int limit = 20,
    PostSort sort = PostSort.number,
    CancelToken? cancelToken,
  }) async {
    final query = FlarumQuery()
        .filter('discussion', discussionId)
        .sort(switch (sort) {
          PostSort.timeAscending => 'createdAt',
          PostSort.timeDescending => '-createdAt',
          PostSort.number => 'number',
        })
        .page(offset: offset, limit: limit)
        .include(['user'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields);
    return _list('/api/posts', query, cancelToken: cancelToken);
  }

  Future<FlarumPage<PostInfo>?> listInitialByDiscussion({
    required String discussionId,
    int replyLimit = 10,
    CancelToken? cancelToken,
  }) {
    final query = FlarumQuery()
        .filter('discussion', discussionId)
        .sort('number')
        .page(offset: 0, limit: replyLimit + 1)
        .include(['user'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields);
    return _list('/api/posts', query, cancelToken: cancelToken);
  }

  Future<Posts?> getByIds(List<int> ids) async {
    if (ids.isEmpty) return Posts({}, {}, {});
    final query = FlarumQuery()
        .filter('id', ids.join(','))
        .include(['user', 'discussion'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields);
    final response = await client.get<Object?>(
      '/api/posts',
      query: query.build(),
    );
    return parsePosts(response.data);
  }

  Future<Posts?> getPostsById(List<int> ids) => getByIds(ids);

  Future<FlarumPage<PostInfo>?> listByAuthor({
    required String username,
    int offset = 0,
    int limit = 20,
  }) {
    final query = FlarumQuery()
        .filter('author', username)
        .filter('type', 'comment')
        .sort('-createdAt')
        .page(offset: offset, limit: limit)
        .include(['user', 'discussion'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields);
    return _list('/api/posts', query);
  }

  Future<Posts?> getPostsByAuthor({
    required String username,
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final query = FlarumQuery()
        .filter('author', username)
        .filter('type', 'comment')
        .sort('-createdAt')
        .page(offset: offset, limit: limit)
        .include(['user', 'discussion'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields);
    final response = await client.get<Object?>(
      '/api/posts',
      query: query.build(),
      cancelToken: cancelToken,
    );
    return parsePosts(response.data);
  }

  /// 回复全文搜索（`GET /api/posts?filter[q]=…&filter[type]=comment`）。
  ///
  /// 只搜评论型回复（排除事件帖），并 include 所属讨论以便展示标题。
  /// 返回 [Posts]（含 `discussions` 映射）与分页信息。
  Future<PostSearchPage> search({
    required String key,
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final query = FlarumQuery()
        .filter('q', key)
        .filter('type', 'comment')
        .sort('-createdAt')
        .page(offset: offset, limit: limit)
        .include(['user', 'discussion'])
        .fields('posts', PostQueries.fields)
        .fields('users', DiscussionQueries.userFields)
        .fields('discussions', ['title', 'slug', 'commentCount']);
    final response = await client.get<Object?>(
      '/api/posts',
      query: query.build(),
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    final parsed = parsePostsDocument(document);
    final next = document.links['next']?.toString();
    return PostSearchPage(
      posts: parsed,
      nextUrl: next == null || next.isEmpty ? null : next,
      total: int.tryParse(document.meta['total']?.toString() ?? ''),
    );
  }

  Future<PostInfo?> create(String discussionId, String content) async {
    final response = await client.post<Object?>(
      '/api/posts',
      data: {
        'data': {
          'type': 'posts',
          'attributes': {'content': content},
          'relationships': {
            'discussion': {
              'data': {'type': 'discussions', 'id': discussionId},
            },
          },
        },
      },
    );
    return parsePost(response.data);
  }

  Future<PostInfo?> createPost(String discussionId, String content) =>
      create(discussionId, content);

  Future<PostInfo?> like(String id, bool isLiked) async {
    final response = await client.patch<Object?>(
      '/api/posts/$id',
      data: {
        'data': {
          'type': 'posts',
          'id': id,
          'attributes': {'isLiked': isLiked},
        },
      },
    );
    return parsePost(response.data);
  }

  Future<PostInfo?> likePost(String id, bool isLiked) => like(id, isLiked);

  // ─────────────────────────── fof-reactions ───────────────────────────

  /// 给帖子添加 / 切换 / 取消反应。
  ///
  /// [reactionId] 为 null 表示取消当前反应。fof-reactions 复用帖子 PATCH
  /// 端点，通过 `reaction` 属性写入（与网页端 `PostReaction` 组件一致）。
  /// 返回更新后的帖子（含最新 `reactionCounts` / `userReaction`）。
  Future<PostInfo?> react(String id, String? reactionId) async {
    final response = await client.patch<Object?>(
      '/api/posts/$id',
      data: {
        'data': {
          'type': 'posts',
          'id': id,
          'attributes': {'reaction': reactionId},
        },
      },
    );
    return parsePost(response.data);
  }

  // ─────────────────────────── fof-best-answer ───────────────────────────

  /// 将 [postId] 设为所属讨论的最佳答案（或取消）。
  ///
  /// fof-best-answer 通过 PATCH 讨论的 `bestAnswerPost` 关系实现；
  /// 传 null 取消。返回更新后的讨论（含 `hasBestAnswer` / `bestAnswerPost`）。
  Future<Object?> setBestAnswer({
    required String discussionId,
    String? postId,
  }) async {
    final response = await client.patch<Object?>(
      '/api/discussions/$discussionId',
      data: {
        'data': {
          'type': 'discussions',
          'id': discussionId,
          'relationships': {
            'bestAnswerPost': {
              'data': postId == null
                  ? null
                  : {'type': 'posts', 'id': postId},
            },
          },
        },
      },
    );
    return response.data;
  }

  // ─────────────────────────── flarum-approval ───────────────────────────

  /// 审核通过帖子（flarum-approval）。
  Future<PostInfo?> approve(String id) async {
    final response = await client.patch<Object?>(
      '/api/posts/$id',
      data: {
        'data': {
          'type': 'posts',
          'id': id,
          'attributes': {'isApproved': true},
        },
      },
    );
    return parsePost(response.data);
  }

  // ─────────────────────────── flarum-flags ───────────────────────────

  /// 举报帖子（flarum-flags）。
  ///
  /// [reason] 为举报理由，[detail] 为补充说明（可选）。
  Future<bool> flag(
    String postId, {
    required String reason,
    String? detail,
  }) async {
    final attributes = <String, Object?>{'reason': reason};
    if (detail != null && detail.trim().isNotEmpty) {
      attributes['reasonDetail'] = detail.trim();
    }
    final response = await client.post<Object?>(
      '/api/flags',
      data: {
        'data': {
          'type': 'flags',
          'attributes': attributes,
          'relationships': {
            'post': {
              'data': {'type': 'posts', 'id': postId},
            },
          },
        },
      },
    );
    final status = response.statusCode ?? 0;
    return status == 200 || status == 201;
  }

  // ─────────────────────────── flarum-lock / sticky ───────────────────────────

  /// 锁定 / 解锁讨论（flarum-lock）。
  Future<bool> setLocked(String discussionId, bool locked) async {
    final response = await client.patch<Object?>(
      '/api/discussions/$discussionId',
      data: {
        'data': {
          'type': 'discussions',
          'id': discussionId,
          'attributes': {'isLocked': locked},
        },
      },
    );
    return response.statusCode == 200;
  }

  /// 置顶 / 取消置顶讨论（flarum-sticky）。
  Future<bool> setSticky(String discussionId, bool sticky) async {
    final response = await client.patch<Object?>(
      '/api/discussions/$discussionId',
      data: {
        'data': {
          'type': 'discussions',
          'id': discussionId,
          'attributes': {'isSticky': sticky},
        },
      },
    );
    return response.statusCode == 200;
  }

  // ─────────────────────────── flarum-subscriptions ───────────────────────────

  /// 设置讨论关注状态（flarum-subscriptions）。
  ///
  /// [subscription] 为 `follow` / `ignore` / null（取消）。
  Future<bool> setSubscription(
    String discussionId,
    String? subscription,
  ) async {
    final response = await client.patch<Object?>(
      '/api/discussions/$discussionId',
      data: {
        'data': {
          'type': 'discussions',
          'id': discussionId,
          'attributes': {'subscription': subscription},
        },
      },
    );
    return response.statusCode == 200;
  }

  Future<FlarumPage<PostInfo>?> _list(
    String path,
    FlarumQuery? query, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      path,
      query: query?.build(),
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    final parsed = parsePostsDocument(document);
    final next = document.links['next']?.toString();
    final prev = document.links['prev']?.toString();
    return FlarumPage(
      items: parsed.posts.values.toList(growable: false),
      nextUrl: next == null || next.isEmpty ? null : next,
      prevUrl: prev == null || prev.isEmpty ? null : prev,
      total: int.tryParse(document.meta['total']?.toString() ?? ''),
    );
  }
}
