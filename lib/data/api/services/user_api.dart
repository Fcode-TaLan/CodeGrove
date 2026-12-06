import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_endpoint.dart';
import 'package:codegrove/data/api/flarum_page.dart';
import 'package:codegrove/data/api/flarum_query.dart';
import 'package:codegrove/data/api/mappers/badge_mapper.dart';
import 'package:codegrove/data/api/mappers/mapper_support.dart';
import 'package:codegrove/data/api/mappers/user_mapper.dart';
import 'package:codegrove/data/model/badge.dart';
import 'package:codegrove/data/model/group_info.dart';
import 'package:codegrove/data/model/users.dart';

import 'api_parsing.dart';

enum UserSort {
  unknown,
  username,
  usernameD,
  joinedAtD,
  joinedAt,
  discussionCountD,
  discussionCount,
  expD,
  exp,
}

class UserApi {
  UserApi(this.client);

  final FlarumApiClient client;

  Future<UserInfo?> getByNameOrId(
    String idOrSlug, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '/api/users/$idOrSlug',
      query: FlarumQuery()
          .include(['groups'])
          .fields('users', DiscussionQueries.userDetailFields)
          .build(),
      cancelToken: cancelToken,
    );
    return parseUser(response.data);
  }

  /// 用户目录 / 用户搜索。
  ///
  /// [q] 非空时走 Flarum 核心的 `filter[q]` 全文搜索（需要 `searchUsers`
  /// 权限，未授权返回 403）。为空时是普通目录列表。
  Future<FlarumPage<UserInfo>?> directory({
    int limit = 100,
    int offset = 0,
    UserSort sort = UserSort.unknown,
    int? groupId,
    String? q,
    CancelToken? cancelToken,
  }) async {
    final sortValue = switch (sort) {
      UserSort.username => 'username',
      UserSort.usernameD => '-username',
      UserSort.joinedAt => 'joinedAt',
      UserSort.joinedAtD => '-joinedAt',
      UserSort.discussionCount => 'discussionCount',
      UserSort.discussionCountD => '-discussionCount',
      UserSort.exp => 'exp',
      UserSort.expD => '-exp',
      UserSort.unknown => '-joinedAt',
    };
    final query = FlarumQuery()
        .page(offset: offset, limit: limit)
        .sort(sortValue)
        .include(['groups'])
        .fields('users', [
          ...DiscussionQueries.userFields,
          'joinedAt',
          'joinTime',
          'discussionCount',
          'commentCount',
          'lastSeenAt',
          'groups',
        ]);
    if (groupId != null && groupId > 0) {
      query.filter('group', groupId.toString());
    }
    final keyword = q?.trim() ?? '';
    if (keyword.isNotEmpty) {
      query.filter('q', keyword);
    }
    final response = await client.get<Object?>(
      '/api/users',
      query: query.build(),
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    final users = const UserMapper().documentList(document);
    final next = document.links['next']?.toString();
    return FlarumPage(
      items: users,
      nextUrl: next == null || next.isEmpty ? null : next,
      total: int.tryParse(document.meta['total']?.toString() ?? ''),
    );
  }

  Future<List<GroupInfo>> groups({CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '/api/groups',
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    const mapper = UserMapper();
    return [
      for (final resource in documentResources(document))
        if (resource.type == 'groups') mapper.groupItem(resource),
    ];
  }

  Future<List<UserBadge>> badges(int userId, {CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '/api/users/$userId',
      query: FlarumQuery().include([
        'userBadges',
        'userBadges.badge',
        'userBadges.badge.category',
      ]).build(),
      cancelToken: cancelToken,
    );
    return const BadgeMapper().userBadgeList(documentOf(response.data));
  }

  Future<bool> update(
    int userId, {
    required Map<String, dynamic> attributes,
  }) async {
    final response = await client.post<Object?>(
      '/api/users/$userId',
      data: {
        'data': {
          'type': 'users',
          'id': userId.toString(),
          'attributes': attributes,
        },
      },
      options: Options(headers: {'x-http-method-override': 'PATCH'}),
    );
    return response.statusCode == 200;
  }

  Future<bool> uploadAvatar({
    required int userId,
    required Uint8List fileData,
    required String fileName,
  }) async {
    final response = await client.post<Object?>(
      '/api/users/$userId/avatar',
      data: FormData.fromMap({
        'avatar': MultipartFile.fromBytes(fileData, filename: fileName),
      }),
      options: Options(contentType: 'multipart/form-data'),
    );
    return response.statusCode == 200;
  }

  /// 创建认证申请（ramon-verified）：`POST /api/verification-requests`。
  ///
  /// [reason] 为空时不发送该字段；[documentType] / [documentPath] 同理，
  /// 服务端对不在白名单内的 `documentType` 会置为 null。
  Future<bool> createVerificationRequest({
    String reason = '',
    String documentType = '',
    String documentPath = '',
  }) async {
    final attributes = <String, dynamic>{};
    final trimmedReason = reason.trim();
    if (trimmedReason.isNotEmpty) attributes['reason'] = trimmedReason;
    final trimmedType = documentType.trim();
    if (trimmedType.isNotEmpty) attributes['documentType'] = trimmedType;
    final trimmedPath = documentPath.trim();
    if (trimmedPath.isNotEmpty) attributes['documentPath'] = trimmedPath;

    final response = await client.post<Object?>(
      '/api/verification-requests',
      data: {
        'data': {'type': 'verification-requests', 'attributes': attributes},
      },
    );
    final code = response.statusCode ?? 0;
    return code == 200 || code == 201;
  }

  /// 上传认证证件（ramon-verified）：`POST /api/verified/documents`。
  ///
  /// multipart 字段名 `document`；成功时响应体为
  /// `{ "documentPath": "/assets/verified/<uid>/<file>" }`。
  Future<String> uploadVerificationDocument({
    required Uint8List fileData,
    required String fileName,
  }) async {
    final response = await client.post<Object?>(
      '/api/verified/documents',
      data: FormData.fromMap({
        'document': MultipartFile.fromBytes(fileData, filename: fileName),
      }),
      options: Options(contentType: 'multipart/form-data'),
    );
    final data = response.data;
    if (data is Map) {
      final path = data['documentPath']?.toString().trim() ?? '';
      if (path.isNotEmpty) return path;
    }
    throw StateError('verification document upload returned no documentPath');
  }
}
