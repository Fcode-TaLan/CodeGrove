/*
 * @Author: khfahqp khfahqp@gmail.com
 * @LastEditors: khfahqp khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */
import 'package:fin_ui/fin_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/widgets.dart';

abstract final class ForumIcons {
  const ForumIcons._();

  static const IconData feed = FUIIcons.home;
  static const IconData feedFilled = FUIIcons.homeFilled;

  static const IconData forum = FUIIcons.list;
  static const IconData forumFilled = FUIIcons.appsFilled;

  static const IconData tags = FUIIcons.filter;
  static const IconData tagsFilled = FUIIcons.filter;

  static const IconData notifications = FUIIcons.notification;
  static const IconData notificationsFilled = FUIIcons.notificationActive;
  static const IconData mention = FluentIcons.comment_mention_24_regular;

  static const IconData profile = FUIIcons.person;
  static const IconData profileFilled = FUIIcons.person;
  static const IconData follow = FluentIcons.person_add_24_regular;

  static const IconData compose = FluentIcons.compose_24_regular;
  static const IconData reply = FluentIcons.arrow_reply_24_regular;
  static const IconData comments = FluentIcons.comment_multiple_24_regular;
  static const IconData commentsFilled = FluentIcons.comment_multiple_24_filled;

  static const IconData like = FluentIcons.thumb_like_24_regular;
  static const IconData likeFilled = FluentIcons.thumb_like_24_filled;

  static const IconData bookmark = FluentIcons.bookmark_24_regular;
  static const IconData bookmarkFilled = FluentIcons.bookmark_24_filled;

  static const IconData share = FluentIcons.share_24_regular;
  static const IconData shareFilled = FluentIcons.share_24_filled;
  static const IconData image = FluentIcons.image_24_regular;
  static const IconData code = FUIIcons.bug;
  static const IconData attachment = FluentIcons.attach_24_regular;
  static const IconData send = FluentIcons.send_24_regular;
  static const IconData upload = FluentIcons.arrow_upload_24_regular;
  static const IconData sortAscending =
      FluentIcons.arrow_sort_up_lines_24_regular;
  static const IconData sortDescending =
      FluentIcons.arrow_sort_down_lines_24_regular;
  static const IconData backToTop = FluentIcons.arrow_up_24_regular;
  static const IconData locked = FluentIcons.lock_closed_24_filled;
  static const IconData unlocked = FluentIcons.lock_open_24_regular;
  static const IconData folder = FluentIcons.folder_24_regular;
  static const IconData folderFilled = FluentIcons.folder_24_filled;
  static const IconData document = FluentIcons.document_24_regular;

  static const IconData badge = FluentIcons.ribbon_24_regular;
  static const IconData badgeFilled = FluentIcons.ribbon_24_filled;

  static const IconData people = FluentIcons.people_team_24_regular;
  static const IconData peopleFilled = FluentIcons.people_team_24_filled;

  static const IconData cache = FUIIcons.chart;
  static const IconData level = FluentIcons.arrow_trending_24_regular;
  static const IconData more = FUIIcons.more;

  static const IconData github = FluentIcons.link_24_regular;
  static const IconData video = FluentIcons.video_24_regular;
  static const IconData globe = FluentIcons.globe_24_regular;

  static const IconData hot = FluentIcons.fire_24_regular;
  static const IconData sticky = FluentIcons.pin_24_filled;
  static const IconData superSticky = FluentIcons.star_24_filled;

  static const IconData edit = FluentIcons.edit_24_regular;

  // ─────────────────────────── 帖子扩展操作 ───────────────────────────
  /// 表情反应（fof-reactions）。
  static const IconData reaction = FluentIcons.emoji_24_regular;
  static const IconData reactionFilled = FluentIcons.emoji_24_filled;
  static const IconData reactionAdd = FluentIcons.emoji_add_24_regular;

  /// 举报（flarum-flags）。
  static const IconData flag = FluentIcons.flag_24_regular;
  static const IconData flagFilled = FluentIcons.flag_24_filled;

  /// 审核通过（flarum-approval）。
  static const IconData approve = FluentIcons.checkmark_circle_24_regular;
  static const IconData approveFilled = FluentIcons.checkmark_circle_24_filled;

  /// 待审核提示。
  static const IconData pending = FluentIcons.hourglass_24_regular;

  /// 最佳答案（fof-best-answer）。
  static const IconData bestAnswer = FluentIcons.ribbon_star_24_regular;
  static const IconData bestAnswerFilled = FluentIcons.ribbon_star_24_filled;

  // ─────────────────────────── 用户资料扩展 ───────────────────────────
  /// 认证徽章（ramon-verified）。
  static const IconData verified = FluentIcons.checkmark_starburst_24_regular;
  static const IconData verifiedFilled =
      FluentIcons.checkmark_starburst_24_filled;

  /// 生日（ernestdefoe-calendar）。
  static const IconData birthday = FluentIcons.food_cake_24_regular;

  /// 邀请 / 推荐（linkrobins-referral）。
  static const IconData invite = FluentIcons.person_add_24_regular;

  /// 邮件摘要（ernestdefoe-digest-mail）。
  static const IconData mail = FluentIcons.mail_24_regular;
  static const IconData mailFilled = FluentIcons.mail_24_filled;

  /// 上传统计（fof-upload）。
  static const IconData uploadCloud = FluentIcons.cloud_arrow_up_24_regular;

  /// 安全 / 权限（ianm-twofactor 等）。
  static const IconData shield = FluentIcons.shield_checkmark_24_regular;
  static const IconData shieldFilled = FluentIcons.shield_checkmark_24_filled;
  static const IconData shieldOff = FluentIcons.shield_dismiss_24_regular;
  static const IconData shieldKey = FluentIcons.shield_keyhole_24_regular;
  static const IconData qrCode = FluentIcons.qr_code_24_regular;
  static const IconData key = FluentIcons.key_24_regular;
  static const IconData copy = FluentIcons.copy_24_regular;
  static const IconData backupCodes = FluentIcons.document_key_20_regular;

  // ─────────────────────────── 积分系统 ───────────────────────────
  static const IconData points = FluentIcons.coin_multiple_24_regular;
  static const IconData pointsFilled = FluentIcons.coin_multiple_24_filled;
  static const IconData shop = FluentIcons.building_shop_24_regular;
  static const IconData backpack = FluentIcons.backpack_24_regular;
  static const IconData trade = FluentIcons.arrow_swap_24_regular;

  static const IconData avatarDecoration = FluentIcons.person_circle_24_regular;
  static const IconData nameDecoration = FluentIcons.text_effects_24_regular;
  static const IconData coverDecoration = FluentIcons.image_24_regular;
  static const IconData titleDecoration = FluentIcons.document_header_24_regular;
  static const IconData postHighlight = FluentIcons.highlight_24_regular;
  static const IconData groupOffer = FluentIcons.people_community_24_regular;

  static const IconData gift = FluentIcons.gift_24_regular;
  static const IconData cart = FluentIcons.cart_24_regular;
  static const IconData trophy = FluentIcons.trophy_24_regular;
  static const IconData accept = FluentIcons.checkmark_circle_24_filled;
  static const IconData reject = FluentIcons.dismiss_circle_24_regular;

  // ─────────────────────────── 媒体嵌入 ───────────────────────────
  /// 帖子内嵌视频（fof/formatting + liufencn-mediaembed）。
  static const IconData mediaVideo = FluentIcons.video_clip_24_regular;
  static const IconData mediaVideoFilled = FluentIcons.play_circle_24_filled;

  /// 帖子内嵌音频（网易云音乐单曲等）。
  static const IconData mediaAudio = FluentIcons.music_note_2_24_regular;
  static const IconData mediaAudioFilled = FluentIcons.music_note_2_24_filled;

  /// 播放按钮。
  static const IconData play = FluentIcons.play_24_filled;

  /// 在外部浏览器中打开。
  static const IconData openInBrowser = FluentIcons.globe_24_regular;

  /// 在对应的移动端 App 中打开（B 站等）。
  static const IconData openInApp = FluentIcons.phone_24_regular;

  /// 重新加载。
  static const IconData refresh = FluentIcons.arrow_sync_24_regular;

  // ─────────────────────────── 通用状态 ───────────────────────────
  static const IconData warning = FluentIcons.warning_24_regular;
  static const IconData warningFilled = FluentIcons.warning_24_filled;
  static const IconData checkmark = FUIIcons.checkmark;
  static const IconData checkmarkCircle = FluentIcons.checkmark_circle_24_regular;
  static const IconData checkmarkCircleFilled = FUIIcons.check;
  static const IconData error = FluentIcons.error_circle_24_regular;
  static const IconData info = FluentIcons.info_24_regular;
}
