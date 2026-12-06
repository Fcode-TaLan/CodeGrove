import 'dart:async';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart' as cached_image;
import 'package:dio/dio.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:get/get.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/model/group_info.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:codegrove/utils/cache_utils.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/string_util.dart';

class UserProfileController {
  UserProfileController({required this.userId});

  final int userId;
  final UserRepo repository = getIt<UserRepo>();
  final ForumRepository forumRepo = getIt<ForumRepository>();
  final cacheManager = CacheUtils.avatarCacheManager;
  final Rxn<UserInfo> profile = Rxn<UserInfo>();
  final RxBool isProfileLoading = false.obs;
  final RxBool isAvatarUploading = false.obs;
  final RxBool isBioUpdating = false.obs;
  final RxBool isNicknameUpdating = false.obs;
  final RxBool isEmailUpdating = false.obs;
  final RxBool isVerificationRequesting = false.obs;
  final RxBool isDigestUpdating = false.obs;
  final RxBool detailsExpanded = false.obs;
  final CancelToken _cancelToken = CancelToken();
  Future<void>? _loadingTask;
  Timer? _refreshTimer;
  DateTime? _lastRemoteLoadAt;
  bool _initialized = false;
  bool _expAnimationPlayed = false;

  static const refreshInterval = Duration(minutes: 15);

  void _ensurePeriodicRefresh() {
    _refreshTimer ??= Timer.periodic(refreshInterval, (_) {
      unawaited(load(force: true));
    });
  }

  UserInfo? get info => profile.value;
  set info(UserInfo? value) => profile.value = value;
  bool get initialized => _initialized;
  bool get hasExpData => info?.expInfo != null;
  RxBool get isLoading => isProfileLoading;

  Future<void> load({bool force = false}) async {
    _ensurePeriodicRefresh();
    final lastRemoteLoadAt = _lastRemoteLoadAt;
    if (!force &&
        info != null &&
        lastRemoteLoadAt != null &&
        DateTime.now().difference(lastRemoteLoadAt) < refreshInterval) {
      isProfileLoading.value = false;
      return;
    }
    final activeTask = _loadingTask;
    if (activeTask != null) return activeTask;

    final task = _loadInternal();
    _loadingTask = task;
    await task;
  }

  Future<void> _loadInternal() async {
    if (userId <= 0) {
      LogUtil.warn('[UserProfileController] invalid user id: $userId');
      isProfileLoading.value = false;
      return;
    }
    if (info == null) isProfileLoading.value = true;
    try {
      final cached = await repository.getCachedUserInfoByNameOrId(
        userId.toString(),
      );
      if (cached != null && info == null) {
        info = cached;
        _initialized = true;
        isProfileLoading.value = false;
      }
      final result = await repository.getUserInfoByNameOrId(
        userId.toString(),
        cancelToken: _cancelToken,
      );
      if (result.error?.type == RepoErrorType.cancelled) return;
      final remote = result.data;
      if (remote == null) {
        LogUtil.error('[UserProfileController] empty user response: $userId');
        return;
      }
      info = info?.mergedWith(remote) ?? remote;
      _lastRemoteLoadAt = DateTime.now();
      if (info?.expInfo == null) _expAnimationPlayed = true;
      _initialized = true;
    } catch (error, stackTrace) {
      LogUtil.errorE('[UserProfileController] load failed', error, stackTrace);
    } finally {
      _loadingTask = null;
      isProfileLoading.value = false;
    }
  }

  bool isMe() {
    return info != null &&
        repository.isLogin &&
        info?.id == repository.user?.id;
  }

  String getLastSeenAt() {
    if (info == null) return '';
    if (isMe()) return AppLocalizations.of(Get.context!)!.userOnline;
    try {
      final date = info?.lastSeenAt ?? fallbackTime;
      return StringUtil.timeStampToAgoDate(date.millisecondsSinceEpoch ~/ 1000);
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] parse last seen failed',
        error,
        stackTrace,
      );
      return '';
    }
  }

  String getRegisterAt() {
    if (info == null) return '';
    try {
      final date = info?.joinTime ?? fallbackTime;
      return StringUtil.timeStampToAgoDate(date.millisecondsSinceEpoch ~/ 1000);
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] parse join time failed',
        error,
        stackTrace,
      );
      return '';
    }
  }

  String buildExpString() {
    final expInfo = info?.expInfo;
    if (expInfo == null) return '';
    return '${expInfo.expLevel} 路 ${expInfo.expTotal} / '
        '${expInfo.expTotal + expInfo.expNextNeed}';
  }

  double getExpPercent() => (info?.expInfo?.expPercent ?? 0) / 100;

  bool shouldAnimateExp() {
    return !_expAnimationPlayed && info?.expInfo != null;
  }

  void markExpAnimationPlayed() => _expAnimationPlayed = true;

  void toggleDetailsExpanded() {
    detailsExpanded.value = !detailsExpanded.value;
  }

  List<String> getGroupNames() {
    return getGroups().map((group) => group.name).toList();
  }

  /// 用户所属用户组（已过滤空名），保留图标 / 颜色供 UI 渲染。
  List<GroupInfo> getGroups() {
    return info?.groups?.list
            .where((group) => group.name.trim().isNotEmpty)
            .toList() ??
        const <GroupInfo>[];
  }

  String getProfileBio() {
    final value = info?.bio.trim() ?? '';
    return value.isEmpty
        ? AppLocalizations.of(Get.context!)!.userBioEmpty
        : value;
  }

  String getUsernameLabel() {
    final value = info?.username.trim() ?? '';
    return value.isEmpty ? '--' : '@$value';
  }

  String getEmailLabel() {
    final value = info?.email.trim() ?? '';
    return value.isEmpty
        ? AppLocalizations.of(Get.context!)!.userFieldHidden
        : value;
  }

  String getUserIdLabel() {
    final value = info?.id;
    return value == null || value < 0 ? '--' : value.toString();
  }

  // ─────────────────────────── 扩展字段 ───────────────────────────

  /// 当前论坛的扩展开关（来自 `/api` 根属性缓存）。
  ForumExtensionFlags get extensions =>
      forumRepo.cachedForumInfo?.extensions ?? const ForumExtensionFlags();

  /// 用户的认证档位；未认证或档位不存在时为 null。
  VerifiedTier? get verifiedTier {
    final user = info;
    if (user == null || !user.hasVerifiedBadge) return null;
    return extensions.verifiedTier(user.verifiedTier);
  }

  /// 认证档位的显示文案：优先用站长配置的 label，其次回退到档位 id。
  String getVerifiedTierLabel() {
    final tier = verifiedTier;
    if (tier != null && tier.label.trim().isNotEmpty) return tier.label;
    final raw = info?.verifiedTier.trim() ?? '';
    return raw.isEmpty ? '' : raw;
  }

  /// 认证档位的主题色（解析自十六进制字符串）；无效时返回 null。
  Color? getVerifiedTierColor() => CalendarColors.parseHex(verifiedTier?.color);

  /// 生日文案（`yyyy-MM-dd`）；未设置时返回空串。
  String getBirthdayLabel() {
    final date = info?.calendarBirthday;
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  /// 邮件摘要频率的本地化文案；未开启时返回空串。
  String getDigestFrequencyLabel() {
    final l10n = AppLocalizations.of(Get.context!);
    if (l10n == null) return '';
    return switch (info?.digestFrequency.trim() ?? '') {
      'daily' => l10n.userDigestDaily,
      'weekly' => l10n.userDigestWeekly,
      'monthly' => l10n.userDigestMonthly,
      _ => '',
    };
  }

  /// 是否允许编辑昵称：本人且有 `canEditNickname` 权限。
  bool get canEditNickname => isMe() && (info?.canEditNickname ?? false);

  /// 是否允许编辑简介：本人且有 `canEditBio` 权限。
  bool get canEditBio => isMe() && (info?.canEditBio ?? false);

  /// 是否允许查看简介：本人始终可见；他人取决于 `canViewBio`。
  bool get canViewBio => isMe() || (info?.canViewBio ?? false);

  /// 头像是否被站长锁定（锁定后不可自行更换）。
  bool get isAvatarLocked => info?.isAvatarLocked ?? false;

  /// 是否可以申请认证（本人、有权限、且没有待处理的申请）。
  bool get canRequestVerification =>
      isMe() &&
      (info?.canRequestVerification ?? false) &&
      !(info?.hasPendingVerificationRequest ?? false);

  /// 是否已有待处理的认证申请。
  bool get hasPendingVerificationRequest =>
      info?.hasPendingVerificationRequest ?? false;

  /// 简介最大长度（fof-user-bio）；0 表示服务端未限制。
  int get bioMaxLength => extensions.userBioMaxLength;

  /// 是否有上传数据可展示（fof-upload）。
  bool get hasUploadStats =>
      extensions.canUpload || (info?.uploadCountAll ?? 0) > 0;

  /// 是否有推荐数据可展示（linkrobins-referral）。
  bool get hasReferralStats =>
      extensions.referralEnabled || (info?.referralCount ?? 0) > 0;

  /// 是否有最佳答案数据可展示（fof-best-answer）。
  bool get hasBestAnswerStats => (info?.bestAnswerCount ?? 0) > 0;

  /// 是否有认证信息可展示（本人或已认证用户）。
  bool get hasVerifiedInfo =>
      (info?.hasVerifiedBadge ?? false) ||
      (isMe() && (info?.canRequestVerification ?? false));

  /// 是否有生日可展示。
  bool get hasBirthday => info?.calendarBirthday != null;

  /// 是否有邮件摘要信息可展示（仅本人）。
  bool get hasDigestInfo => isMe() && extensions.hasDigest;

  /// 申请认证（ramon-verified）。
  ///
  /// 返回完整的 [RepoResult]，调用方可据此展示服务端的具体错误文案
  /// （如「已有待处理申请」「必须上传证件」）。成功后会刷新资料，
  /// 刷新失败时本地标记为「有待处理申请」以保持 UI 一致。
  Future<RepoResult<void>> requestVerification({
    String reason = '',
    String documentType = '',
    String documentPath = '',
  }) async {
    if (!canRequestVerification) {
      return const RepoResult.failure(RepoError.operationFailed);
    }
    isVerificationRequesting.value = true;
    try {
      final result = await repository.requestVerification(
        reason: reason,
        documentType: documentType,
        documentPath: documentPath,
      );
      if (result.isFailure) return result;
      if (!await _refreshAfterMutation() && info != null) {
        info = info!.copyWith(hasPendingVerificationRequest: true);
      }
      return result;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] request verification failed',
        error,
        stackTrace,
      );
      return RepoResult.failure(RepoError.unknown(error, stackTrace));
    } finally {
      isVerificationRequesting.value = false;
    }
  }

  /// 上传认证证件（ramon-verified），成功时返回服务端分配的 `documentPath`。
  Future<RepoResult<String>> uploadVerificationDocument({
    required Uint8List fileData,
    required String fileName,
  }) {
    return repository.uploadVerificationDocument(
      fileData: fileData,
      fileName: fileName,
    );
  }

  /// 设置邮件摘要频率（ernestdefoe-digest-mail）；空串表示关闭。
  Future<bool> setDigestFrequency(String frequency) async {
    if (!isMe()) return false;
    final value = frequency.trim();
    isDigestUpdating.value = true;
    try {
      final result = await repository.updateDigestFrequency(
        repository.userId,
        value,
      );
      if (result.isFailure) return false;
      if (!await _refreshAfterMutation() && info != null) {
        info = info!.copyWith(digestFrequency: value);
      }
      return true;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] update digest failed',
        error,
        stackTrace,
      );
      return false;
    } finally {
      isDigestUpdating.value = false;
    }
  }

  Future<bool> uploadAvatarBytes({
    required Uint8List fileData,
    required String fileName,
  }) async {
    if (!isMe()) return false;
    final currentAvatarUrl =
        info?.avatarUrl ?? repository.user?.avatarUrl ?? '';
    isAvatarUploading.value = true;
    try {
      final result = await repository.uploadAvatar(
        userId: repository.userId,
        fileData: fileData,
        fileName: fileName,
      );
      if (result.isFailure) return false;
      if (currentAvatarUrl.isNotEmpty) {
        await cached_image.CachedNetworkImage.evictFromCache(
          currentAvatarUrl,
          cacheKey: currentAvatarUrl,
          cacheManager: cacheManager,
        );
      }
      cacheManager.store.emptyMemoryCache();
      await _refreshAfterMutation();
      return true;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] upload avatar failed',
        error,
        stackTrace,
      );
      return false;
    } finally {
      isAvatarUploading.value = false;
    }
  }

  Future<bool> updateBioText(String bio) async {
    if (!isMe()) return false;
    final value = bio.trim();
    isBioUpdating.value = true;
    try {
      final result = await repository.updateBio(repository.userId, value);
      if (result.isFailure) return false;
      if (!await _refreshAfterMutation() && info != null) {
        info = info!.copyWith(bio: value);
      }
      return true;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] update bio failed',
        error,
        stackTrace,
      );
      return false;
    } finally {
      isBioUpdating.value = false;
    }
  }

  Future<bool> updateNicknameText(String nickname) async {
    if (!isMe()) return false;
    final username = info?.username.trim() ?? repository.user?.username.trim();
    if (username == null || username.isEmpty) return false;
    final value = nickname.trim();
    isNicknameUpdating.value = true;
    try {
      final result = await repository.updateNickname(
        userId: repository.userId,
        username: username,
        nickname: value,
      );
      if (result.isFailure) return false;
      if (!await _refreshAfterMutation() && info != null) {
        info = info!.copyWith(displayName: value);
      }
      return true;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] update nickname failed',
        error,
        stackTrace,
      );
      return false;
    } finally {
      isNicknameUpdating.value = false;
    }
  }

  Future<bool> _refreshAfterMutation() async {
    final refreshed = await repository.refreshCurrentUser();
    if (refreshed && repository.user != null) {
      info = repository.user;
      _initialized = true;
      return true;
    }
    return false;
  }

  /// 修改邮箱。
  ///
  /// 返回 null 表示成功；否则返回错误类型供页面映射提示文案。
  /// Flarum 收到新邮箱后只发送确认邮件，不会立刻改写 `email` 字段，
  /// 因此成功后**不要**用本地值覆盖 `info.email`，而是刷新用户资料
  /// 让服务端返回最新状态（含 `isEmailConfirmed`）。
  Future<RepoError?> updateEmailText(String email) async {
    if (!isMe()) return RepoError.operationFailed;
    final value = email.trim();
    isEmailUpdating.value = true;
    try {
      final result = await repository.updateEmail(repository.userId, value);
      if (result.isFailure) return result.error;
      await _refreshAfterMutation();
      return null;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserProfileController] update email failed',
        error,
        stackTrace,
      );
      return RepoError.unknown(error, stackTrace);
    } finally {
      isEmailUpdating.value = false;
    }
  }

  void dispose() {
    _refreshTimer?.cancel();
    if (!_cancelToken.isCancelled) {
      _cancelToken.cancel('User profile closed.');
    }
  }
}
