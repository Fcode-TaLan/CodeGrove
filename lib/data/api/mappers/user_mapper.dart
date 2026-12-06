import 'package:codegrove/data/api/json_api/json_api_document.dart';
import 'package:codegrove/data/api/json_api/json_api_resource.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/group_info.dart';
import 'package:codegrove/data/model/users.dart';

import 'mapper_support.dart';

class UserMapper {
  const UserMapper();

  UserInfo? document(JsonApiDocument document) {
    final resource = documentResource(document);
    if (resource == null || resource.type != 'users') return null;
    return resourceItem(resource, document: document);
  }

  List<UserInfo> documentList(JsonApiDocument document) {
    return [
      for (final resource in documentResources(document))
        if (resource.type == 'users')
          resourceItem(resource, document: document),
    ];
  }

  UserInfo resourceItem(JsonApiResource resource, {JsonApiDocument? document}) {
    final attrs = JsonReader(resource.attributes);
    final groups = document == null
        ? const <GroupInfo>[]
        : [
            for (final group in document.includedMany(resource, 'groups'))
              groupItem(group),
          ];
    final rawBirthday = attrs['calendarBirthday'];
    return UserInfo(
      resource.intId,
      attrs.string('username'),
      attrs.string('displayName', attrs.string('username')),
      attrs.string('avatarUrl'),
      attrs.dateTime(
        attrs.contains('joinedAt') ? 'joinedAt' : 'joinTime',
        DateTime.utc(1980),
      ),
      attrs.integer('discussionCount'),
      attrs.integer('commentCount'),
      attrs.dateTime('lastSeenAt', DateTime.utc(1980)),
      attrs.string('email'),
      groups.isEmpty ? null : Groups(list: groups),
      attrs.string('bio'),
      avatarSrcset: attrs.string('avatarSrcset'),
      expInfo: attrs.contains('expLevel')
          ? ExpInfo(
              attrs.string('expLevel'),
              attrs.integer('expTotal'),
              attrs.integer('expPercent'),
              attrs.string('expNext'),
              attrs.integer('expNextNeed'),
            )
          : null,
      isVerified: attrs.boolean('isVerified'),
      verifiedTier: attrs.string('verifiedTier'),
      verifiedNickname: attrs.string('verifiedNickname'),
      calendarBirthday: rawBirthday == null || rawBirthday.toString().isEmpty
          ? null
          : DateTime.tryParse(rawBirthday.toString()),
      referralCount: attrs.integer('referralCount'),
      digestFrequency: attrs.string('digestFrequency'),
      canEditNickname: attrs.boolean('canEditNickname'),
      canEditBio: attrs.boolean('canEditBio'),
      canViewBio: attrs.boolean('canViewBio'),
      isAvatarLocked: attrs.boolean('isAvatarLocked'),
      canRequestVerification: attrs.boolean('canRequestVerification'),
      hasPendingVerificationRequest: attrs.boolean(
        'hasPendingVerificationRequest',
      ),
      hasUploadedAvatar: attrs.boolean('hasUploadedAvatar'),
      bestAnswerCount: attrs.integer('bestAnswerCount'),
      uploadCountAll: attrs.integer('fof-upload-uploadCountAll'),
      uploadCountCurrent: attrs.integer('fof-upload-uploadCountCurrent'),
      // ianm-twofactor（仅本人）
      twoFactorEnabled: attrs.boolean('twoFactorEnabled'),
      canDisableTwoFactor: attrs.boolean('canDisable2FA'),
      mustEnableTwoFactor: attrs.boolean('mustEnable2FA'),
      backupCodesRemaining: attrs.integer('backupCodesRemaining'),
      // Flarum 核心只对本人下发该字段；他人视角缺省视为已确认，
      // 避免列表页误标「未确认」。
      isEmailConfirmed: attrs.contains('isEmailConfirmed')
          ? attrs.boolean('isEmailConfirmed')
          : true,
    );
  }

  GroupInfo groupItem(JsonApiResource resource) {
    final attrs = JsonReader(resource.attributes);
    return GroupInfo(
      id: resource.intId,
      name: attrs.string('namePlural', attrs.string('nameSingular')),
      color: attrs.string('color', '#FFFFFF'),
      icon: attrs.string('icon'),
    );
  }
}
