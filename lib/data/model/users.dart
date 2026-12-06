/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */
import 'package:codegrove/utils/string_util.dart';
import 'package:flutter/foundation.dart';

import 'group_info.dart';

const _notProvided = Object();

@immutable
class UserInfo {
  final int id;
  final String username;
  final String displayName;
  final String avatarUrl;
  final String avatarSrcset;
  final DateTime joinTime;
  final DateTime lastSeenAt;
  final int discussionCount;
  final int commentCount;
  final String email;
  final String bio;
  final Groups? groups;
  final ExpInfo? expInfo;

  // ── 扩展字段（ramon-verified / calendar / referral / digest / 权限） ──

  /// 是否已通过 ramon-verified 认证。
  final bool isVerified;

  /// 认证档位 id（对应 [ForumExtensionFlags.verifiedTiers] 中的 [VerifiedTier.id]）。
  final String verifiedTier;

  /// 认证时使用的昵称快照（站长可据此判断是否改名）。
  final String verifiedNickname;

  /// 生日（ernestdefoe-calendar），未设置时为 null。
  final DateTime? calendarBirthday;

  /// 通过 linkrobins-referral 邀请的人数。
  final int referralCount;

  /// 邮件摘要频率（ernestdefoe-digest-mail）：`daily` / `weekly` / `monthly` / 空表示关闭。
  final String digestFrequency;

  /// 权限标志（服务端按 actor 计算，仅对本人或管理员有意义）。
  final bool canEditNickname;
  final bool canEditBio;
  final bool canViewBio;
  final bool isAvatarLocked;
  final bool canRequestVerification;
  final bool hasPendingVerificationRequest;
  final bool hasUploadedAvatar;

  /// 被采纳为最佳答案的次数（fof-best-answer）。
  final int bestAnswerCount;

  /// fof-upload 上传计数（全部 / 本期）。
  final int uploadCountAll;
  final int uploadCountCurrent;

  // ── 两步验证（ianm-twofactor，仅本人可见） ──

  /// 是否已开启两步验证。
  final bool twoFactorEnabled;

  /// 是否允许自行停用两步验证（站长可强制某些用户组保持开启）。
  final bool canDisableTwoFactor;

  /// 站长是否强制要求开启两步验证（未开启时登录后需先设置）。
  final bool mustEnableTwoFactor;

  /// 剩余的恢复码数量。
  final int backupCodesRemaining;

  /// 邮箱是否已确认（Flarum 核心，仅本人可见）。
  ///
  /// 修改邮箱后服务端会向新地址发送确认邮件，在用户点击链接前
  /// 该值为 false；未确认的账号通常无法发帖。
  final bool isEmailConfirmed;

  const UserInfo(
    this.id,
    this.username,
    this.displayName,
    this.avatarUrl,
    this.joinTime,
    this.discussionCount,
    this.commentCount,
    this.lastSeenAt,
    this.email,
    this.groups,
    this.bio, {
    this.avatarSrcset = '',
    this.expInfo,
    this.isVerified = false,
    this.verifiedTier = '',
    this.verifiedNickname = '',
    this.calendarBirthday,
    this.referralCount = 0,
    this.digestFrequency = '',
    this.canEditNickname = false,
    this.canEditBio = false,
    this.canViewBio = false,
    this.isAvatarLocked = false,
    this.canRequestVerification = false,
    this.hasPendingVerificationRequest = false,
    this.hasUploadedAvatar = false,
    this.bestAnswerCount = 0,
    this.uploadCountAll = 0,
    this.uploadCountCurrent = 0,
    this.twoFactorEnabled = false,
    this.canDisableTwoFactor = false,
    this.mustEnableTwoFactor = false,
    this.backupCodesRemaining = 0,
    this.isEmailConfirmed = true,
  });

  /// 认证档位是否有效（已认证且有档位 id）。
  bool get hasVerifiedBadge => isVerified && verifiedTier.trim().isNotEmpty;

  /// 是否开启了邮件摘要。
  bool get hasDigest => digestFrequency.trim().isNotEmpty;

  /// 服务端是否下发了两步验证相关属性（ianm-twofactor 已安装且为本人）。
  ///
  /// 该扩展**不会**在论坛 `/api` 根属性中暴露「已启用」标志，
  /// 因此这是客户端判断 2FA 功能是否可用的唯一可靠依据。
  bool get hasTwoFactorInfo =>
      canDisableTwoFactor || mustEnableTwoFactor || twoFactorEnabled;

  UserInfo copyWith({
    int? id,
    String? username,
    String? displayName,
    String? avatarUrl,
    DateTime? joinTime,
    int? discussionCount,
    int? commentCount,
    DateTime? lastSeenAt,
    String? email,
    Object? groups = _notProvided,
    String? bio,
    String? avatarSrcset,
    Object? expInfo = _notProvided,
    bool? isVerified,
    String? verifiedTier,
    String? verifiedNickname,
    Object? calendarBirthday = _notProvided,
    int? referralCount,
    String? digestFrequency,
    bool? canEditNickname,
    bool? canEditBio,
    bool? canViewBio,
    bool? isAvatarLocked,
    bool? canRequestVerification,
    bool? hasPendingVerificationRequest,
    bool? hasUploadedAvatar,
    int? bestAnswerCount,
    int? uploadCountAll,
    int? uploadCountCurrent,
    bool? twoFactorEnabled,
    bool? canDisableTwoFactor,
    bool? mustEnableTwoFactor,
    int? backupCodesRemaining,
    bool? isEmailConfirmed,
  }) {
    return UserInfo(
      id ?? this.id,
      username ?? this.username,
      displayName ?? this.displayName,
      avatarUrl ?? this.avatarUrl,
      joinTime ?? this.joinTime,
      discussionCount ?? this.discussionCount,
      commentCount ?? this.commentCount,
      lastSeenAt ?? this.lastSeenAt,
      email ?? this.email,
      identical(groups, _notProvided) ? this.groups : groups as Groups?,
      bio ?? this.bio,
      avatarSrcset: avatarSrcset ?? this.avatarSrcset,
      expInfo: identical(expInfo, _notProvided)
          ? this.expInfo
          : expInfo as ExpInfo?,
      isVerified: isVerified ?? this.isVerified,
      verifiedTier: verifiedTier ?? this.verifiedTier,
      verifiedNickname: verifiedNickname ?? this.verifiedNickname,
      calendarBirthday: identical(calendarBirthday, _notProvided)
          ? this.calendarBirthday
          : calendarBirthday as DateTime?,
      referralCount: referralCount ?? this.referralCount,
      digestFrequency: digestFrequency ?? this.digestFrequency,
      canEditNickname: canEditNickname ?? this.canEditNickname,
      canEditBio: canEditBio ?? this.canEditBio,
      canViewBio: canViewBio ?? this.canViewBio,
      isAvatarLocked: isAvatarLocked ?? this.isAvatarLocked,
      canRequestVerification:
          canRequestVerification ?? this.canRequestVerification,
      hasPendingVerificationRequest:
          hasPendingVerificationRequest ?? this.hasPendingVerificationRequest,
      hasUploadedAvatar: hasUploadedAvatar ?? this.hasUploadedAvatar,
      bestAnswerCount: bestAnswerCount ?? this.bestAnswerCount,
      uploadCountAll: uploadCountAll ?? this.uploadCountAll,
      uploadCountCurrent: uploadCountCurrent ?? this.uploadCountCurrent,
      twoFactorEnabled: twoFactorEnabled ?? this.twoFactorEnabled,
      canDisableTwoFactor: canDisableTwoFactor ?? this.canDisableTwoFactor,
      mustEnableTwoFactor: mustEnableTwoFactor ?? this.mustEnableTwoFactor,
      backupCodesRemaining: backupCodesRemaining ?? this.backupCodesRemaining,
      isEmailConfirmed: isEmailConfirmed ?? this.isEmailConfirmed,
    );
  }

  UserInfo mergedWith(UserInfo? info) {
    if (info == null) return this;
    final nextDisplayName = info.displayName.trim();
    final nextAvatarUrl = info.avatarUrl.trim();
    final nextAvatarSrcset = info.avatarSrcset.trim();
    return copyWith(
      displayName: nextDisplayName.isNotEmpty ? info.displayName : displayName,
      avatarUrl: nextAvatarUrl.isNotEmpty ? info.avatarUrl : avatarUrl,
      avatarSrcset: nextAvatarSrcset.isNotEmpty
          ? info.avatarSrcset
          : avatarSrcset,
      discussionCount: info.discussionCount > 0 || discussionCount <= 0
          ? info.discussionCount
          : discussionCount,
      commentCount: info.commentCount > 0 || commentCount <= 0
          ? info.commentCount
          : commentCount,
      lastSeenAt: info.lastSeenAt.isAfter(DateTime.utc(1981))
          ? info.lastSeenAt
          : lastSeenAt,
      email: info.email.trim().isNotEmpty ? info.email : email,
      bio: info.bio.trim().isNotEmpty ? info.bio : bio,
      groups: info.groups ?? groups,
      expInfo: info.expInfo ?? expInfo,
      // 扩展字段：新数据优先，但空档位 / 未认证不覆盖已有的认证信息
      // （列表接口的字段集可能比详情接口少）。
      isVerified: info.isVerified || isVerified,
      verifiedTier: info.verifiedTier.trim().isNotEmpty
          ? info.verifiedTier
          : verifiedTier,
      verifiedNickname: info.verifiedNickname.trim().isNotEmpty
          ? info.verifiedNickname
          : verifiedNickname,
      calendarBirthday: info.calendarBirthday ?? calendarBirthday,
      referralCount: info.referralCount > 0 ? info.referralCount : referralCount,
      digestFrequency: info.digestFrequency.trim().isNotEmpty
          ? info.digestFrequency
          : digestFrequency,
      // 权限标志以最新响应为准（它们随 actor 变化，旧值可能过期）。
      canEditNickname: info.canEditNickname || canEditNickname,
      canEditBio: info.canEditBio || canEditBio,
      canViewBio: info.canViewBio || canViewBio,
      isAvatarLocked: info.isAvatarLocked || isAvatarLocked,
      canRequestVerification:
          info.canRequestVerification || canRequestVerification,
      hasPendingVerificationRequest: info.hasPendingVerificationRequest,
      hasUploadedAvatar: info.hasUploadedAvatar || hasUploadedAvatar,
      bestAnswerCount: info.bestAnswerCount > 0
          ? info.bestAnswerCount
          : bestAnswerCount,
      uploadCountAll: info.uploadCountAll > 0
          ? info.uploadCountAll
          : uploadCountAll,
      uploadCountCurrent: info.uploadCountCurrent > 0
          ? info.uploadCountCurrent
          : uploadCountCurrent,
      // 两步验证状态以最新响应为准（启用 / 停用后旧值即过期）。
      twoFactorEnabled: info.twoFactorEnabled,
      canDisableTwoFactor: info.canDisableTwoFactor || canDisableTwoFactor,
      mustEnableTwoFactor: info.mustEnableTwoFactor || mustEnableTwoFactor,
      backupCodesRemaining: info.twoFactorEnabled
          ? info.backupCodesRemaining
          : (twoFactorEnabled ? backupCodesRemaining : 0),
      // 邮箱确认状态以最新响应为准；但他人视角（无该字段）不覆盖本人已知状态。
      isEmailConfirmed: info.email.trim().isNotEmpty
          ? info.isEmailConfirmed
          : isEmailConfirmed,
    );
  }

  static final UserInfo deletedUser = UserInfo(
    -1,
    "[deleted]",
    "[deleted]",
    "",
    fallbackTime,
    0,
    0,
    fallbackTime,
    "",
    null,
    "",
  );

  static final UserInfo guestUser = UserInfo(
    -1,
    "[GUEST]",
    "[GUEST]",
    "",
    fallbackTime,
    -1,
    -1,
    fallbackTime,
    "",
    null,
    "",
  );

  static UserInfo placeholder(int id) =>
      UserInfo(id, "", "", "", fallbackTime, 0, 0, fallbackTime, "", null, "");

  static String displayLabel(
    UserInfo? user, {
    int? fallbackId,
    String fallback = "",
  }) {
    final displayName = user?.displayName.trim() ?? "";
    if (displayName.isNotEmpty) return displayName;
    final username = user?.username.trim() ?? "";
    if (username.isNotEmpty) return username;
    final fallbackLabel = fallback.trim();
    if (fallbackLabel.isNotEmpty) return fallbackLabel;
    final id = fallbackId ?? user?.id ?? -1;
    if (id > 0) return "#$id";
    return "";
  }
}

@immutable
class ExpInfo {
  final String expLevel; // "expLevel": "锁链",
  final int expTotal; // "expTotal": 95,
  final int expPercent; // "expPercent": 45,
  final String expNext; //  "expNext": "铁",
  final int expNextNeed; //   "expNextNeed": 55,

  const ExpInfo(
    this.expLevel,
    this.expTotal,
    this.expPercent,
    this.expNext,
    this.expNextNeed,
  );

  static final ExpInfo empty = ExpInfo("", 0, 0, "", 0);
}
