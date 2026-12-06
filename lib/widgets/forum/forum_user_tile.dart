/*
 * @Author: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/widgets/forum/forum_user_avatar.dart';

class ForumUserTile extends StatelessWidget {
  const ForumUserTile({
    super.key,
    required this.name,
    this.subtitle,
    this.avatar,
    this.role,
    this.roleIcon,
    this.online = false,
    this.onTap,
    this.onAction,
    this.actionLabel,
  });

  final String name;
  final String? subtitle;
  final ImageProvider? avatar;
  final String? role;

  /// 角色标签前的图标（通常是用户组的 FontAwesome 图标映射结果）。
  final IconData? roleIcon;
  final bool online;
  final VoidCallback? onTap;
  final VoidCallback? onAction;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return FUISurface(
      onTap: onTap,
      padding: const EdgeInsets.all(FUITokens.gap12),
      child: Row(
        children: [
          ForumUserAvatar(name: name, image: avatar, online: online),
          const SizedBox(width: FUITokens.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.textSecondary, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          if (role != null && role!.isNotEmpty) ...[
            const SizedBox(width: FUITokens.gap8),
            if (roleIcon != null)
              _RolePill(label: role!, icon: roleIcon!)
            else
              FUITag(label: role!, variant: FUITagVariant.neutral),
          ],
          if (onAction != null && actionLabel != null) ...[
            const SizedBox(width: FUITokens.gap8),
            FUIButton(
              label: actionLabel!,
              onPressed: onAction,
              small: true,
              variant: FUIButtonVariant.secondary,
            ),
          ],
        ],
      ),
    );
  }
}

/// 带图标的角色标签，样式与 [FUITag] 的 neutral 变体保持一致。
class _RolePill extends StatelessWidget {
  const _RolePill({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: colors.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
