// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'وِزبِن';

  @override
  String get appTagline => 'نفايات أذكى، مستقبل أنظف';

  @override
  String get login => 'تسجيل الدخول';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get password => 'كلمة المرور';

  @override
  String get emailRequired => 'أدخل البريد الإلكتروني';

  @override
  String get invalidEmail => 'أدخل بريداً إلكترونياً صحيحاً';

  @override
  String get passwordRequired => 'أدخل كلمة المرور';

  @override
  String get welcomeBack => 'مرحباً بعودتك';

  @override
  String get loginSubtitle => 'سجّل الدخول لإدارة محطة الفرز الذكية.';

  @override
  String get demoCredentials => 'دخول المسؤول';

  @override
  String get dashboard => 'لوحة التحكم';

  @override
  String get bins => 'السلال';

  @override
  String get activity => 'النشاط';

  @override
  String get more => 'المزيد';

  @override
  String get alerts => 'التنبيهات';

  @override
  String get deviceControl => 'التحكم بالجهاز';

  @override
  String get settings => 'الإعدادات';

  @override
  String get itemsDisposedToday => 'العناصر المرمية اليوم';

  @override
  String get totalDisposals => 'إجمالي عمليات الرمي';

  @override
  String get classificationSuccessRate => 'نسبة نجاح التصنيف';

  @override
  String get mostDisposedWasteType => 'أكثر نوع تم رميه';

  @override
  String get wasteDistribution => 'توزيع النفايات';

  @override
  String get stationOverview => 'نظرة عامة';

  @override
  String get recentActivity => 'أحدث الأنشطة';

  @override
  String get viewAll => 'عرض الكل';

  @override
  String get fillLevel => 'نسبة الامتلاء';

  @override
  String get online => 'متصل';

  @override
  String get offline => 'غير متصل';

  @override
  String get busy => 'مشغول';

  @override
  String get returnHome => 'العودة إلى نقطة البداية';

  @override
  String get markAsEmptied => 'تحديد السلة كفارغة';

  @override
  String emptyBinQuestion(int number) {
    return 'هل تريد تحديد السلة $number كفارغة؟';
  }

  @override
  String get emptyBinDescription =>
      'استخدم هذا الخيار فقط بعد تفريغ السلة فعلياً. ستُعاد نسبة امتلائها إلى 0%.';

  @override
  String get emergencyStop => 'إيقاف طارئ';

  @override
  String get emergencyStopQuestion => 'هل تريد إيقاف جهاز الفرز الآن؟';

  @override
  String get emergencyStopDescription => 'سيتوقف الناقل وذراع الفرز فوراً.';

  @override
  String get cancel => 'إلغاء';

  @override
  String get confirmStop => 'إيقاف الجهاز';

  @override
  String get deviceStopped => 'تم إيقاف الجهاز بأمان';

  @override
  String get deviceReady => 'الجهاز جاهز';

  @override
  String get emptyBinSuccess => 'تم تحديد السلة كفارغة';

  @override
  String get metal => 'معدن';

  @override
  String get plastic => 'بلاستيك';

  @override
  String get paper => 'ورق';

  @override
  String get other => 'أخرى';

  @override
  String binNumber(int number) {
    return 'السلة $number';
  }

  @override
  String confidence(int value) {
    return 'دقة التصنيف $value%';
  }

  @override
  String routedTo(String bin) {
    return 'وُجّه إلى $bin';
  }

  @override
  String minutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دقيقة',
      few: '$count دقائق',
      two: 'دقيقتين',
      one: 'دقيقة واحدة',
    );
    return 'قبل $_temp0';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ساعة',
      few: '$count ساعات',
      two: 'ساعتين',
      one: 'ساعة واحدة',
    );
    return 'قبل $_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يوماً',
      few: '$count أيام',
      two: 'يومين',
      one: 'يوم واحد',
    );
    return 'قبل $_temp0';
  }

  @override
  String monthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شهراً',
      few: '$count أشهر',
      two: 'شهرين',
      one: 'شهر واحد',
    );
    return 'قبل $_temp0';
  }

  @override
  String yearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سنة',
      few: '$count سنوات',
      two: 'سنتين',
      one: 'سنة واحدة',
    );
    return 'قبل $_temp0';
  }

  @override
  String get all => 'الكل';

  @override
  String get noActivity => 'لا يوجد نشاط لعرضه';

  @override
  String get noAlerts => 'لا توجد تنبيهات حالية';

  @override
  String get noAlertsDescription => 'تعمل المحطة بصورة طبيعية.';

  @override
  String get highFillAlert => 'مستوى امتلاء مرتفع';

  @override
  String get lowConfidenceAlert => 'انخفاض دقة التصنيف';

  @override
  String get needsAttention => 'بحاجة إلى متابعة';

  @override
  String get theme => 'المظهر';

  @override
  String get language => 'اللغة';

  @override
  String get light => 'فاتح';

  @override
  String get dark => 'داكن';

  @override
  String get system => 'حسب النظام';

  @override
  String get english => 'الإنجليزية';

  @override
  String get arabic => 'العربية';

  @override
  String get appearance => 'المظهر واللغة';

  @override
  String get notifications => 'الإشعارات';

  @override
  String get pushNotifications => 'الإشعارات الفورية';

  @override
  String get pushNotificationsSubtitle =>
      'استلام تحديثات حالة المحطة والتنبيهات';

  @override
  String get thresholds => 'حدود التنبيه';

  @override
  String get fillAlertThreshold => 'حد تنبيه امتلاء السلة';

  @override
  String get lowConfidenceThreshold => 'حد تنبيه انخفاض دقة التصنيف';

  @override
  String get administratorProfile => 'ملف المسؤول';

  @override
  String get administrator => 'مسؤول المحطة';

  @override
  String get adminEmail => 'admin@wisbin.local';

  @override
  String get application => 'التطبيق';

  @override
  String version(String version) {
    return 'الإصدار $version';
  }

  @override
  String get logout => 'تسجيل الخروج';

  @override
  String get logoutQuestion => 'هل تريد تسجيل الخروج من وِزبِن؟';

  @override
  String get logoutDescription => 'ستعود إلى شاشة تسجيل الدخول.';

  @override
  String get status => 'الحالة';

  @override
  String get deviceMode => 'وضع الجهاز';

  @override
  String get automatic => 'الفرز التلقائي';

  @override
  String get conveyor => 'الناقل';

  @override
  String get sortingArm => 'ذراع الفرز';

  @override
  String get connected => 'متصل';

  @override
  String get lastSync => 'تمت المزامنة الآن';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get loading => 'جارٍ تحميل بيانات المحطة…';

  @override
  String get offlineMessage => 'بيانات المحطة غير متاحة في وضع عدم الاتصال.';

  @override
  String get errorMessage => 'حدث خطأ. يرجى المحاولة مرة أخرى.';

  @override
  String get success => 'تم بنجاح';

  @override
  String get close => 'إغلاق';

  @override
  String get configurationTitle => 'الإعداد مطلوب';

  @override
  String get configurationMissing =>
      'يتطلب وضع Supabase رابطاً صحيحاً ومفتاح نشر. شغّل التطبيق مع قيم --dart-define المطلوبة.';

  @override
  String get checkingSession => 'جارٍ التحقق من جلسة المسؤول…';

  @override
  String get signingIn => 'جارٍ تسجيل الدخول…';

  @override
  String get invalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get administratorRequired => 'هذا الحساب ليس مسؤولاً نشطاً في وِزبِن.';

  @override
  String get networkError =>
      'تعذر الاتصال بوِزبِن. تحقق من الشبكة وحاول مجدداً.';

  @override
  String get noDevice => 'لم يتم العثور على جهاز وِزبِن';

  @override
  String get noDeviceDescription => 'أضف جهازاً وفعّله قبل فتح لوحة التحكم.';

  @override
  String get acknowledge => 'تأكيد الاطلاع';

  @override
  String get acknowledged => 'تم الاطلاع';

  @override
  String get commandQueued => 'تمت إضافة الأمر إلى قائمة الانتظار بأمان';

  @override
  String get invalidCommand => 'معلمات الأمر غير صحيحة.';

  @override
  String get commandFailed => 'تعذر إنشاء الأمر.';

  @override
  String get maintenance => 'صيانة';

  @override
  String get errorStatus => 'خطأ';
}
