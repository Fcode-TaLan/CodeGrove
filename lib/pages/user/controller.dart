import 'package:get/get.dart';
import 'package:codegrove/pages/points/controller.dart';
import 'package:codegrove/pages/user/controllers/user_following_controller.dart';
import 'package:codegrove/pages/user/controllers/user_profile_controller.dart';
import 'package:codegrove/pages/user/controllers/user_replies_controller.dart';
import 'package:codegrove/pages/user/controllers/user_topics_controller.dart';

/// 用户主页分区。
///
/// [trade] 只在他人主页出现（交易必须从对方主页发起），
/// 数据复用全局 [PointsController]，不单独建子控制器。
enum UserPageSection { info, comments, topics, following, trade, assets }

class UserPageController extends GetxController {
  UserPageController({required this.userId}) {
    profileController = UserProfileController(userId: userId);
    repliesController = UserRepliesController(
      profileController: profileController,
    );
    topicsController = UserTopicsController(
      profileController: profileController,
    );
    followingController = UserFollowingController();
  }

  final int userId;
  final Rx<UserPageSection> currentSection = UserPageSection.info.obs;
  late final UserProfileController profileController;
  late final UserRepliesController repliesController;
  late final UserTopicsController topicsController;
  late final UserFollowingController followingController;

  /// 全局积分控制器（交易数据来源）；未注册时为 null。
  PointsController? get pointsController =>
      Get.isRegistered<PointsController>(tag: PointsController.tag)
      ? Get.find<PointsController>(tag: PointsController.tag)
      : null;

  /// 是否对该用户显示「交易」分区：已登录、不是自己、且论坛开启了交易。
  bool get canTradeWithUser {
    final points = pointsController;
    if (points == null) return false;
    return points.tradeAvailable && points.myUserId != userId;
  }

  Future<void> selectSection(UserPageSection section) async {
    if (currentSection.value == section) return;
    currentSection.value = section;
    await ensureSectionLoaded(section);
  }

  Future<void> ensureSectionLoaded(UserPageSection section) async {
    switch (section) {
      case UserPageSection.info:
      case UserPageSection.assets:
        await profileController.load();
      case UserPageSection.comments:
        await repliesController.initialize();
      case UserPageSection.topics:
        await topicsController.initialize();
      case UserPageSection.following:
        await followingController.initialize();
      case UserPageSection.trade:
        await pointsController?.loadTrades();
    }
  }

  @override
  void onClose() {
    profileController.dispose();
    repliesController.dispose();
    topicsController.dispose();
    followingController.dispose();
    super.onClose();
  }
}
