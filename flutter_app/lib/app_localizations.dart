import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'river_model.dart';

/// In-app copy for Simplified Chinese and English.
///
/// Kept as one class with a locale flag so every string has an English and a
/// Chinese branch side by side.
class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  bool get zh => locale.languageCode == 'zh';

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const delegate = _AppDelegate();
  static const supportedLocales = [Locale('zh'), Locale('en')];

  // Shared actions.
  String get retry => zh ? '重试' : 'Retry';
  String get cancel => zh ? '取消' : 'Cancel';
  String get save => zh ? '保存' : 'Save';
  String get delete => zh ? '删除' : 'Delete';
  String get add => zh ? '添加' : 'Add';
  String get close => zh ? '关闭' : 'Close';
  String get done => zh ? '完成' : 'Done';
  String get edit => zh ? '编辑' : 'Edit';
  String get requiredField => zh ? '必填' : 'Required';
  String get optionalField => zh ? '可选' : 'Optional';
  String get name => zh ? '名称' : 'Name';

  // Shell and settings.
  String get tabTimeFlow => zh ? '时间流' : 'Time flow';
  String get tabReview => zh ? '复盘' : 'Review';
  String get tabSettings => zh ? '设置' : 'Settings';
  String get settings => zh ? '设置' : 'Settings';
  String get preferences => zh ? '偏好' : 'Preferences';
  String get language => zh ? '语言' : 'Language';
  String get appearance => zh ? '外观' : 'Appearance';
  String get liveUpdates => zh ? '实时更新' : 'Live updates';
  String get liveUpdatesOn => zh ? '已开启' : 'On';
  String get liveUpdatesOff => zh ? '未开启' : 'Off';
  String get recordsSection => zh ? '记录管理' : 'Records';
  String get categories => zh ? '分类管理' : 'Categories';
  String get goals => zh ? '目标管理' : 'Goals';
  String get followSystem => zh ? '跟随系统' : 'System';
  String get simplifiedChinese => zh ? '简体中文' : 'Simplified Chinese';
  String get english => 'English';
  String get light => zh ? '浅色' : 'Light';
  String get dark => zh ? '深色' : 'Dark';
  String previewBrightness(Brightness brightness) => zh
      ? '时间流预览 · ${brightness == Brightness.dark ? '深色' : '浅色'}'
      : 'Time flow preview · ${brightness == Brightness.dark ? 'Dark' : 'Light'}';
  String get themeMode => zh ? '主题模式' : 'Theme mode';
  String get accentColor => zh ? '主题色' : 'Accent color';
  String get liquidGlass => zh ? '液态玻璃' : 'Liquid glass';
  String accentColorLabel(String color) =>
      zh ? '主题色 · $color' : 'Accent color · $color';
  String get glassOff => zh ? '关闭' : 'Off';
  String get glassStandard => zh ? '标准' : 'Standard';
  String get glassUltra => zh ? '极致' : 'Ultra';
  String get aboutSection => zh ? '关于' : 'About';
  String get aboutApp => zh ? '关于 Time River' : 'About Time River';
  String versionLabel(String version) => zh ? '版本 $version' : 'Version $version';
  String get appTagline => zh
      ? '离线优先的时间记录与复盘应用，记录仅保存在本机。'
      : 'Offline-first time tracking and review. Every record stays on your device.';
  String get sourceLicense => zh ? '开源协议' : 'License';
  String get sourceLicenseValue => 'MIT';
  String get sourceLicenseNote => zh
      ? '本仓库源码采用 MIT 协议开源。应用界面依赖 prism_ui（GPL-3.0），分发安装包整体遵循 GPL-3.0 协议。'
      : 'The source code is licensed under MIT. The UI depends on prism_ui (GPL-3.0), so distributed builds comply with GPL-3.0 as a whole.';
  String get sourceRepository => zh ? '开源仓库' : 'Source repository';
  String get linkCopied => zh ? '已复制仓库链接' : 'Repository link copied';
  String get openSourceLicenses => zh ? '开源许可' : 'Open-source licenses';
  String get loadingLicenses => zh ? '正在读取许可信息' : 'Loading licenses';
  String licenseCount(int count) =>
      zh ? '$count 份许可' : (count == 1 ? '1 license' : '$count licenses');

  // Timeline.
  String get loadError =>
      zh ? '无法读取记录。原有数据未修改。' : 'Couldn’t read your records. Existing data was not changed.';
  String get loadingRecords => zh ? '正在读取记录' : 'Loading records';
  String get saving => zh ? '正在保存' : 'Saving';
  String get stop => zh ? '结束' : 'Stop';
  String get timerRunning => zh ? '正在计时' : 'Running';
  String get stopTimerAccessibility => zh ? '结束计时并保存' : 'Stop timer and save';
  String timerRunningAccessibility(String title) =>
      zh ? '$title，正在计时' : '$title, running';
  String get stopAndSave => zh ? '结束并保存' : 'Stop and save';
  String get startRecording => zh ? '开始记录' : 'Start recording';
  String get recordedToday => zh ? '今日已记录' : 'Recorded today';
  String runningTitle(String title) =>
      zh ? '计时中 · $title' : 'Running · $title';
  String get todayRecords => zh ? '今日记录' : 'Today’s records';
  String get dayRecords => zh ? '当日记录' : 'Records';
  String get backfill => zh ? '补记' : 'Add past';
  String get previousDay => zh ? '前一天' : 'Previous day';
  String get today => zh ? '今天' : 'Today';
  String get nextDay => zh ? '后一天' : 'Next day';
  String recordedSummary(String duration, {required bool counting}) => zh
      ? '已记录 $duration${counting ? ' · 停止后计入统计' : ''}'
      : 'Recorded $duration${counting ? ' · counted after stopping' : ''}';
  String get emptyDay => zh ? '这一天还没有记录' : 'No records for this day yet';
  String get startingAt => zh ? '开始' : 'Started at';
  String runningStartedAt(DateTime date) =>
      zh ? '${clockTime(date)} 开始' : 'Started at ${clockTime(date)}';
  String elapsed({required String duration}) =>
      zh ? '已进行 $duration' : 'Elapsed $duration';

  // Review.
  String get review => zh ? '复盘' : 'Review';
  String get previousPeriod => zh ? '上一个周期' : 'Previous period';
  String get nextPeriod => zh ? '下一个周期' : 'Next period';
  String get currentPeriod => zh ? '当前' : 'Current';
  String get moreStats => zh ? '更多统计' : 'More stats';
  String get wholeDay => zh ? '全天' : 'the day';
  String get period => zh ? '周期' : 'the period';
  String get fullPeriod => zh ? '完整周期' : 'the full period';
  String get timeDistribution => zh ? '时间分布' : 'Time distribution';
  String get noFinishedRecords => zh
      ? '还没有已结束的记录，也可以先写下此刻的想法。'
      : 'No finished records yet. You can still note what’s on your mind.';
  String runningAndCounting(String title) => zh
      ? '$title正在计时，停止后计入统计'
      : '$title is running and will be counted after you stop';
  String get overFullPeriod => zh
      ? '累计记录超过完整周期，环形图最多显示一圈；请查看明细中的重叠记录。'
      : 'Recorded time exceeds the full period, so the ring shows one turn at most. Check the details for overlapping records.';
  String get grayNotCounted => zh ? '灰色部分未计入统计。' : 'Gray time is not counted.';
  String get goalTime => zh ? '目标投入' : 'Goal time';
  String goalCompletedTitle(String title) =>
      zh ? '$title · 已完成' : '$title · Completed';
  String get noGoal => zh ? '未关联目标' : 'No goal';
  String get dailyTrend => zh ? '每日趋势' : 'Daily trend';
  String get allCategories => zh ? '全部分类' : 'All categories';
  String get noMatchingRecords =>
      zh ? '此范围没有匹配记录' : 'No matching records in this range';
  String maxLabel(String duration) =>
      zh ? '上限 $duration' : 'Max $duration';
  String get dailyDetails => zh ? '每日明细' : 'Daily details';
  String get notes => zh ? '随手复盘' : 'Notes';
  String get saved => zh ? '已保存' : 'Saved';
  String get noteLabel => zh ? '随手复盘笔记' : 'Review note';
  String get noteHint =>
      zh ? '有什么发现？下次想怎么安排？' : 'What did you notice? What would you change next time?';
  String get notSavedRetry => zh ? '尚未保存，请重试' : 'Not saved yet. Try again';
  String get otherRecord => zh ? '其他记录' : 'Other record';
  String get recorded => zh ? '已记录' : 'Recorded';
  String get noSubcategory => zh ? '未细分' : 'No subcategory';
  String get recordDetails => zh ? '记录明细' : 'Record details';
  String percentOfPeriod(String percent, String period) =>
      zh ? '占$period $percent' : '$percent of $period';
  String detailWithPercent(String duration, String period, String percent) =>
      zh ? '$duration · 占$period $percent' : '$duration · $percent of $period';
  String periodLabel(TimePeriod period) => switch (period) {
    TimePeriod.day => zh ? '日' : 'Day',
    TimePeriod.week => zh ? '周' : 'Week',
    TimePeriod.month => zh ? '月' : 'Month',
  };

  // Record forms.
  String get startTimer => zh ? '开始计时' : 'Start timer';
  String get switchActivity => zh ? '切换' : 'Switch';
  String get switchToGoal => zh ? '切换到此目标' : 'Switch to goal';
  String get switchTitle => zh ? '切换活动' : 'Switch activity';
  String get switchAction => zh ? '结束当前并开始' : 'Switch timer';
  String switchingFrom(String label) =>
      zh ? '当前：$label' : 'Current: $label';
  String get switchTimeLabel => zh ? '切换时刻' : 'Switch time';
  String get nowLabel => zh ? '现在' : 'Now';
  String minutesAgo(int minutes) => zh ? '$minutes 分钟前' : '${minutes}m ago';
  String get pickTime => zh ? '自选时间' : 'Pick time';
  String switchPreview(String previous, String next) => zh
      ? '上一段计 $previous，新一段已进行 $next'
      : 'Previous $previous · next $next so far';
  String get editRunningTitle => zh ? '编辑进行中' : 'Edit running timer';
  String get editRunningHint => zh
      ? '保存后继续计时，不会结束本次记录。'
      : 'Saving updates this timer without stopping it.';
  String get editRunningTooltip => zh ? '编辑当前计时' : 'Edit running timer';
  String get linkGoalAction => zh ? '关联目标' : 'Link goal';
  String get returnToTimer => zh ? '查看计时' : 'View timer';
  String runningMeta(DateTime startedAt) => zh
      ? '${clockTime(startedAt)} 开始 · 正在计时'
      : 'Started ${clockTime(startedAt)} · Running';
  String get newGoalShort => zh ? '新建目标' : 'New goal';
  String get changeDate => zh ? '修改日期' : 'Change date';
  String get changeTime => zh ? '修改时间' : 'Change time';
  String get subcategoryField => zh ? '子类' : 'Subcategory';
  String get subcategoryPicker => zh ? '细分活动' : 'Subcategory';
  String get noSubcategoryOption => zh ? '不细分' : 'No subcategory';
  String get goal => zh ? '关联目标' : 'Goal';
  String get noGoalOption => zh ? '不关联' : 'No goal';
  String get backfillTitle => zh ? '补记' : 'Add past record';
  String get editRecord => zh ? '编辑记录' : 'Edit record';
  String get categoryField => zh ? '大类' : 'Category';
  String get startLabel => zh ? '开始' : 'Start';
  String get endLabel => zh ? '结束' : 'End';
  String durationLine(String duration) =>
      zh ? '时长 · $duration' : 'Duration · $duration';
  String get unsavedChanges => zh ? '有未保存的更改' : 'Unsaved changes';
  String get keepEditing => zh ? '继续编辑' : 'Keep editing';
  String get discardChanges => zh ? '放弃更改' : 'Discard changes';
  String get saveFailedKept => zh
      ? '未能保存，填写内容已保留。请重试。'
      : 'Couldn’t save. Your changes are kept. Try again.';
  String get addCategory => zh ? '添加分类' : 'Add category';
  String get editCategory => zh ? '编辑分类' : 'Edit category';
  String get categoryName => zh ? '分类名称' : 'Category name';
  String get addSubcategory => zh ? '添加子类' : 'Add subcategory';
  String get editSubcategory => zh ? '编辑子类' : 'Edit subcategory';
  String get deleteSubcategory => zh ? '删除子类' : 'Delete subcategory';
  String get deleteCategory => zh ? '删除分类' : 'Delete category';
  String get noSubcategories => zh ? '还没有子类' : 'No subcategories yet';
  String subcategoryCount(int count) => zh
      ? '$count 个子类'
      : '$count ${count == 1 ? 'subcategory' : 'subcategories'}';
  String get expand => zh ? '展开' : 'Expand';
  String deleteCategoryTitle(String name) =>
      zh ? '删除「$name」？' : 'Delete “$name”?';
  String get deleteCategoryMessage => zh
      ? '子类会一并删除。已有记录的分类不能删除。'
      : 'Its subcategories will be deleted too. A category with records can’t be deleted.';
  String deleteSubcategoryTitle(String name) =>
      zh ? '删除「$name」？' : 'Delete “$name”?';
  String get deleteSubcategoryMessage =>
      zh ? '已有记录的子类不能删除。' : 'A subcategory with records can’t be deleted.';
  String addToCategory(String name) =>
      zh ? '添加到「$name」' : 'Add to “$name”';
  String inCategory(String name) => zh ? '属于「$name」' : 'In “$name”';
  String completedSuffix(String name) =>
      zh ? '$name（已完成）' : '$name (completed)';
  String get icon => zh ? '图标' : 'Icon';
  String get customColor => zh ? '自定义颜色' : 'Custom color';
  String get colorHue => zh ? '色相' : 'Hue';
  String get colorSaturation => zh ? '饱和度' : 'Saturation';
  String get colorLightness => zh ? '亮度' : 'Lightness';
  String get color => zh ? '颜色' : 'Color';
  String get nameHint => zh ? '必填' : 'Required';

  // Goals.
  String get activeGoals => zh ? '未完成目标' : 'Active goals';
  String get addGoal => zh ? '添加目标' : 'Add goal';
  String get firstGoalTitle => zh ? '一件在意的事' : 'Something that matters';
  String get noActiveGoals => zh ? '暂时没有待完成的目标' : 'No active goals';
  String get goalLinkHint =>
      zh ? '关联记录，慢慢看见投入的时间' : 'Link records and see the time you invest';
  String get goalCompletedHint =>
      zh ? '已完成的目标和投入记录仍可查看' : 'Completed goals and their time stay available';
  String get addFirstGoal => zh ? '添加第一个目标' : 'Add your first goal';
  String get completedGoals => zh ? '已完成目标' : 'Completed goals';
  String get noCompletedGoals =>
      zh ? '还没有已完成目标' : 'No completed goals yet';
  String completedOn(String date) => zh ? '完成于 $date' : 'Completed on $date';
  String totalInvested(String duration) =>
      zh ? '累计投入 $duration' : 'Total $duration';
  String get goalUpdateFailed =>
      zh ? '无法更新目标，请重试。' : 'Couldn’t update the goal. Try again.';
  String get goalDetails => zh ? '目标详情' : 'Goal details';
  String get goalNotFound => zh ? '找不到这个目标' : 'Goal not found';
  String get markComplete => zh ? '标记完成' : 'Mark complete';
  String get markActive => zh ? '撤销完成' : 'Mark active';
  String get activityBreakdown => zh ? '活动构成' : 'Activity breakdown';
  String get relatedRecords => zh ? '相关记录' : 'Related records';
  String get noLinkedRecords =>
      zh ? '还没有关联记录' : 'No linked records yet';
  String get noRecordsThisPeriod =>
      zh ? '本期还没有记录' : 'No records in this period';
  String get goalLinkEmptyHint => zh
      ? '下次计时或补记时选择这个目标，投入的时间就会出现在这里。'
      : 'Pick this goal when you start or add a record and its time will appear here.';
  String get goalRangeEmptyHint => zh
      ? '这个时间范围内还没有投入，累计记录仍会保留。'
      : 'No time in this range yet; your total is still kept.';
  String completedOnLine(String date) =>
      zh ? '已完成 · $date' : 'Completed · $date';
  String get cumulativeInvestment => zh ? '累计投入' : 'Total invested';
  String get periodInvestment => zh ? '本期投入' : 'This period';
  String recordCount(int count) => zh
      ? '$count 条'
      : '$count ${count == 1 ? 'record' : 'records'}';
  String get runningCounted => zh
      ? '正在计时，停止后计入累计投入'
      : 'Timer running; it will be added after you stop';
  String todayAndGoal(String today, String target) =>
      zh ? '今日投入 $today · 每日目标 $target' : 'Today $today · Daily goal $target';
  String get addGoalTitle => zh ? '添加目标' : 'Add goal';
  String get editGoal => zh ? '编辑目标' : 'Edit goal';
  String get goalName => zh ? '目标名称' : 'Goal name';
  String get goalDescription => zh ? '简短说明' : 'Description';
  String get goalNameRequired => zh ? '请输入目标名称。' : 'Enter a goal name.';
  String get goalNameExists =>
      zh ? '已有同名目标，请换一个名称。' : 'A goal with this name already exists.';

  // Errors.
  String riverError(RiverInputError error) => switch (error.code) {
    RiverErrorCode.alreadyRunning =>
      zh ? '已有记录正在计时' : 'A timer is already running',
    RiverErrorCode.noActiveTimer =>
      zh ? '当前没有正在计时的记录' : 'No timer is running right now',
    RiverErrorCode.missingCategory => zh ? '请选择大类' : 'Choose a category',
    RiverErrorCode.wrongSubcategory =>
      zh ? '请选择该大类下的子类' : 'Choose a subcategory of this category',
    RiverErrorCode.invalidGoal => zh ? '请选择有效的目标' : 'Choose a valid goal',
    RiverErrorCode.completedGoal =>
      zh ? '请选择未完成的目标' : 'Choose an active goal',
    RiverErrorCode.sameActivity =>
      zh ? '请选择不同的分类或目标' : 'Choose a different category or goal',
    RiverErrorCode.startInFuture =>
      zh ? '开始时间不能在未来' : 'Start time can’t be in the future',
    RiverErrorCode.switchBeforeStart =>
      zh ? '切换时刻必须晚于当前开始时间' : 'Switch time must be after the current start time',
    RiverErrorCode.endNotAfterStart =>
      zh ? '结束时间必须晚于开始时间' : 'End time must be after start time',
    RiverErrorCode.endInFuture =>
      zh ? '结束时间不能在未来' : 'End time can’t be in the future',
    RiverErrorCode.overlap => _overlap(error),
    RiverErrorCode.categoryNameRequired =>
      zh ? '请输入分类名称' : 'Enter a category name',
    RiverErrorCode.categoryExists =>
      zh ? '已有同名分类' : 'A category with this name already exists',
    RiverErrorCode.subcategoryRequired =>
      zh ? '请输入子类名称并选择大类' : 'Enter a subcategory name and choose a category',
    RiverErrorCode.subcategoryExists =>
      zh ? '已有同名子类' : 'A subcategory with this name already exists',
    RiverErrorCode.categoryMissing =>
      zh ? '找不到该分类' : 'Category not found',
    RiverErrorCode.lastCategory =>
      zh ? '至少保留一个分类' : 'Keep at least one category',
    RiverErrorCode.categoryInUse =>
      zh ? '该分类已有记录，不能删除' : 'This category has records and can’t be deleted',
    RiverErrorCode.subcategoryMissing =>
      zh ? '找不到该子类' : 'Subcategory not found',
    RiverErrorCode.subcategoryNameRequired =>
      zh ? '请输入子类名称' : 'Enter a subcategory name',
    RiverErrorCode.subcategoryInUse =>
      zh ? '该子类已有记录，不能删除' : 'This subcategory has records and can’t be deleted',
    RiverErrorCode.goalFields => zh
        ? '请输入目标名称，并设置 1–1440 分钟的每日目标'
        : 'Enter a goal name and a daily target between 1 and 1440 minutes',
    RiverErrorCode.timerStopFailed => zh
        ? '未能保存系统结束操作。请重试。'
        : 'Couldn’t save the system stop. Try again.',
    RiverErrorCode.saveFailed =>
      zh ? '未能保存，请重试。' : 'Couldn’t save. Try again.',
  };

  String _overlap(RiverInputError error) {
    final name = categoryById(error.categoryId ?? '', error.title ?? '');
    final dates = entryDates(error.start!, error.end!);
    return zh ? '与“$name”（$dates）重叠' : 'Overlaps “$name” ($dates)';
  }

  // Dates and durations.
  String shortDate(DateTime date) => zh
      ? '${date.month}月${date.day}日'
      : '${_monthsShort[date.month - 1]} ${date.day}';

  String yearDate(DateTime date) => zh
      ? '${date.year}年${shortDate(date)}'
      : '${_monthsFull[date.month - 1]} ${date.day}, ${date.year}';

  String compactDate(DateTime date, {DateTime? reference}) =>
      date.year == (reference ?? DateTime.now()).year
      ? shortDate(date)
      : yearDate(date);

  String monthYear(DateTime date) => zh
      ? '${date.year}年${date.month}月'
      : '${_monthsFull[date.month - 1]} ${date.year}';

  String weekRange(DateTime start, DateTime end) => zh
      ? '${shortDate(start)} – ${shortDate(start.add(const Duration(days: 6)))}'
      : '${shortDate(start)} – ${shortDate(end)}';

  String dayHeading(DateTime date) => zh
      ? '${date.month}月${date.day}日 · 星期${'一二三四五六日'[date.weekday - 1]}'
      : '${shortDate(date)} · ${_weekdaysFull[date.weekday - 1]}';

  String clockTime(DateTime date) {
    if (zh) {
      return '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
  }

  String entryDates(DateTime start, DateTime end) {
    final dated = DateTime(start.year, start.month, start.day) !=
        DateTime(end.year, end.month, end.day);
    String label(DateTime date) =>
        dated ? '${shortDate(date)} ${clockTime(date)}' : clockTime(date);
    return '${label(start)} – ${label(end)}';
  }

  String duration(num seconds) {
    final minutes = seconds ~/ 60;
    if (minutes == 0) {
      if (zh) return seconds > 0 ? '少于 1 分钟' : '0 分钟';
      return seconds > 0 ? '<1 min' : '0 min';
    }
    if (minutes < 60) return zh ? '$minutes 分钟' : '$minutes min';
    final hours = minutes ~/ 60, rest = minutes % 60;
    return zh ? '$hours 小时 $rest 分' : '$hours hr $rest min';
  }

  String periodCaption(TimePeriod period, DateTime date) {
    final span = period.span(date);
    return switch (period) {
      TimePeriod.day => yearDate(span.start),
      TimePeriod.week => weekRange(
        span.start,
        TimePeriod.day.move(span.end, -1),
      ),
      TimePeriod.month => monthYear(span.start),
    };
  }

  // Built-in category names.
  String category(ActivityCategory category) =>
      categoryById(category.id, category.title);

  String categoryById(String id, String storedTitle) {
    for (var i = 0; i < _categoryZh.length; i++) {
      if (id == _categoryId(i) && storedTitle == _categoryZh[i]) {
        return zh ? _categoryZh[i] : _categoryEn[i];
      }
    }
    return storedTitle;
  }

  String subcategory(ActivitySubcategory subcategory) {
    for (var i = 0; i < _categoryZh.length; i++) {
      for (var j = 0; j < _subcategoryZh[i].length; j++) {
        if (subcategory.id == '${_categoryId(i)}-$j' &&
            subcategory.title == _subcategoryZh[i][j]) {
          return zh ? _subcategoryZh[i][j] : _subcategoryEn[i][j];
        }
      }
    }
    return subcategory.title;
  }

  String colorName(RiverColor color) => zh
      ? const ['蓝色', '紫色', '暖橙', '薄荷', '粉色', '草绿', '靛蓝', '红色', '琥珀', '青色'][color.index]
      : const ['Blue', 'Purple', 'Peach', 'Mint', 'Pink', 'Green', 'Indigo', 'Red', 'Amber', 'Teal'][color.index];

  String iconLabel(String symbol) => zh
      ? _iconZh[symbol] ?? symbol
      : _iconEn[symbol] ?? symbol;

  static const _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _monthsFull = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _weekdaysFull = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  static String _categoryId(int index) =>
      'A1000000-0000-0000-0000-${(index + 1).toString().padLeft(12, '0')}';

  static const _categoryZh = [
    '工作', '学习', '休息', '睡眠', '娱乐',
    '运动', '社交', '饮食', '通勤', '生活事务',
  ];
  static const _categoryEn = [
    'Work', 'Study', 'Rest', 'Sleep', 'Leisure',
    'Exercise', 'Social', 'Food', 'Commute', 'Errands',
  ];
  static const _subcategoryZh = [
    ['深度工作', '会议', '沟通'],
    ['阅读', '课程', '练习'],
    ['放松', '放空', '冥想'],
    ['夜间睡眠', '午睡'],
    ['游戏', '影音', '兴趣'],
    ['散步', '有氧', '力量'],
    ['家人', '朋友', '聚会'],
    ['用餐', '做饭', '茶歇'],
    ['步行', '公共交通', '驾车'],
    ['家务', '购物', '就医'],
  ];
  static const _subcategoryEn = [
    ['Deep work', 'Meetings', 'Communication'],
    ['Reading', 'Courses', 'Practice'],
    ['Relax', 'Unwind', 'Meditation'],
    ['Night sleep', 'Nap'],
    ['Games', 'Videos & music', 'Hobbies'],
    ['Walking', 'Cardio', 'Strength'],
    ['Family', 'Friends', 'Gatherings'],
    ['Meals', 'Cooking', 'Tea break'],
    ['Walking', 'Public transit', 'Driving'],
    ['Chores', 'Shopping', 'Appointments'],
  ];
  static const _iconZh = {
    'circle.grid.2x2.fill': '通用',
    'briefcase': '工作',
    'laptopcomputer': '电脑',
    'book': '学习',
    'book.closed': '阅读',
    'heart': '健康',
    'leaf': '自然',
    'paintbrush': '创作',
    'figure.run': '运动',
    'figure.walk': '散步',
    'music.note': '音乐',
    'moon.zzz': '睡眠',
    'gamecontroller': '娱乐',
    'person.2': '社交',
    'fork.knife': '饮食',
    'tram.fill': '通勤',
    'house': '生活',
  };
  static const _iconEn = {
    'circle.grid.2x2.fill': 'General',
    'briefcase': 'Work',
    'laptopcomputer': 'Computer',
    'book': 'Study',
    'book.closed': 'Reading',
    'heart': 'Health',
    'leaf': 'Nature',
    'paintbrush': 'Create',
    'figure.run': 'Exercise',
    'figure.walk': 'Walk',
    'music.note': 'Music',
    'moon.zzz': 'Sleep',
    'gamecontroller': 'Leisure',
    'person.2': 'Social',
    'fork.knife': 'Food',
    'tram.fill': 'Commute',
    'house': 'Home',
  };
}

class _AppDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'zh' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations(locale));

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}
