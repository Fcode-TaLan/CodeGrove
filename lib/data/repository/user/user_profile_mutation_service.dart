import 'dart:typed_data';

import 'package:codegrove/data/api/services/user_api.dart';
import 'package:codegrove/data/repository/repo_result.dart';

class UserProfileMutationService {
  UserProfileMutationService(this.userApi);

  final UserApi userApi;

  Future<RepoResult<void>> uploadAvatar({
    required int userId,
    required Uint8List fileData,
    required String fileName,
  }) {
    return RepoResult.guardBool(
      () => userApi.uploadAvatar(
        userId: userId,
        fileData: fileData,
        fileName: fileName,
      ),
      name: 'user.uploadAvatar',
    );
  }

  Future<RepoResult<void>> updateBio(int userId, String bio) {
    return RepoResult.guardBool(
      () => userApi.update(userId, attributes: {'bio': bio}),
      name: 'user.updateBio',
    );
  }

  Future<RepoResult<void>> updateNickname({
    required int userId,
    required String username,
    required String nickname,
  }) {
    return RepoResult.guardBool(
      () => userApi.update(
        userId,
        attributes: {'username': username, 'nickname': nickname},
      ),
      name: 'user.updateProfile',
    );
  }

  /// 申请认证（ramon-verified）。
  ///
  /// 协议：`POST /api/verification-requests`（JSON:API `verification-requests`），
  /// `attributes.reason` 选填、最长 1000 字（超出服务端截断）；
  /// `documentType` / `documentPath` 为证件信息，站长开启「必须上传证件」时必填。
  /// 服务端 422 错误键为 `status`（requests_closed / already_verified /
  /// already_pending）或 `documentPath`（document_required）。
  Future<RepoResult<void>> requestVerification(
    int userId, {
    String reason = '',
    String documentType = '',
    String documentPath = '',
  }) {
    return RepoResult.guardBool(
      () => userApi.createVerificationRequest(
        reason: reason,
        documentType: documentType,
        documentPath: documentPath,
      ),
      name: 'user.requestVerification',
    );
  }

  /// 上传认证证件（ramon-verified）。
  ///
  /// `POST /api/verified/documents`，multipart 字段名 `document`，
  /// 成功返回 `{ "documentPath": "/assets/verified/<uid>/<file>" }`，
  /// 该值随后作为 `documentPath` 提交到申请接口。
  Future<RepoResult<String>> uploadVerificationDocument({
    required Uint8List fileData,
    required String fileName,
  }) {
    return RepoResult.guard(
      () => userApi.uploadVerificationDocument(
        fileData: fileData,
        fileName: fileName,
      ),
      name: 'user.uploadVerificationDocument',
    );
  }

  /// 设置邮件摘要频率（ernestdefoe-digest-mail）。
  ///
  /// [frequency] 取 `daily` / `weekly` / `monthly`，空串表示关闭。
  Future<RepoResult<void>> updateDigestFrequency(int userId, String frequency) {
    return RepoResult.guardBool(
      () => userApi.update(
        userId,
        attributes: {'digestFrequency': frequency.isEmpty ? null : frequency},
      ),
      name: 'user.updateDigestFrequency',
    );
  }

  /// 修改邮箱（Flarum 核心 `PATCH /api/users/{id}`）。
  ///
  /// Flarum 收到新的 `email` 后不会直接生效，而是向新地址发送确认邮件，
  /// 用户点击邮件中的链接后才完成更换；在此之前 `isEmailConfirmed`
  /// 变为 false。服务端会校验邮箱格式与唯一性（422 `email`）。
  Future<RepoResult<void>> updateEmail(int userId, String email) {
    return RepoResult.guardBool(
      () => userApi.update(userId, attributes: {'email': email.trim()}),
      name: 'user.updateEmail',
    );
  }
}
