// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'OG Plus';

  @override
  String get superApps => 'Super App';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get selectLanguage => 'Select language';

  @override
  String get english => 'English';

  @override
  String get swahili => 'Swahili';

  @override
  String get appUpdatesTitle => 'App Updates';

  @override
  String get appUpdatesEmpty => 'No updates yet';

  @override
  String get appUpdatesEmptySub =>
      'Check back later for news and improvements.';

  @override
  String get appUpdatesMarkAllRead => 'Mark all as read';

  @override
  String get appUpdatesDismiss => 'Dismiss';

  @override
  String appUpdatesMore(int count) {
    return '+$count more';
  }

  @override
  String get appUpdatesSeeAll => 'See all';

  @override
  String appUpdatesPublishedOn(String date) {
    return 'Published $date';
  }

  @override
  String get appUpdatesPullToRefresh => 'Pull to refresh';

  @override
  String get chooseService => 'Choose the service you want and continue';

  @override
  String get services => 'Services';

  @override
  String get continueText => 'Continue';

  @override
  String get comingSoonMessage => 'This service is coming soon 🚀';

  @override
  String get soon => 'Soon';

  @override
  String opening(String name) {
    return 'Opening $name...';
  }

  @override
  String get onboardingWelcomeTitle => 'Welcome to Og Plus';

  @override
  String get onboardingWelcomeSubtitle =>
      'Your ultimate hub for professional booking services, securely unified in one intelligent experience.';

  @override
  String get onboardingFeaturedTitle => 'Featured: NearbyFundi';

  @override
  String get onboardingFeaturedSubtitle =>
      'Connect instantly with verified technicians, track service tickets, and make secure mobile payments effortlessly.';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get onboardingContinue => 'Continue';

  @override
  String get retry => 'Retry';

  @override
  String get updateViewDetails => 'View Details';

  @override
  String get qrScanner_qrNotOurs =>
      'This QR code is not an OG ONE GROUP app code.';

  @override
  String get qrScanner_back => 'Back';

  @override
  String get qrScanner_torch => 'Torch';

  @override
  String get qrScanner_switchCamera => 'Switch camera';

  @override
  String get qrScanner_scanHint => 'Point the camera at an app QR code';

  @override
  String get qrScanner_cameraPermissionTitle => 'Camera permission needed';

  @override
  String get qrScanner_cameraNotAvailableTitle => 'Camera not available';

  @override
  String get qrScanner_cameraPermissionBody =>
      'Allow camera access in your phone Settings, then try again.';

  @override
  String get qrScanner_cameraNotAvailableBody =>
      'The camera could not be started. Please try again.';

  @override
  String get qrScanner_tryAgain => 'Try again';

  @override
  String get nearbyFundi => 'NearbyFundi';

  @override
  String get msosi => 'Msosi Chap Chap';

  @override
  String get nearbyHealth => 'Nearby Health Facility';

  @override
  String get laundry => 'Laundry';

  @override
  String get osha => 'Osha Papo Hapo';

  @override
  String get hama => 'Hama Chap Chap';

  @override
  String get checkspace => 'CheckSpace App';

  @override
  String get nimepoteza => 'Nimepoteza App';

  @override
  String get safariPoa => 'Safari Poa';

  @override
  String get duma => 'Duma App';

  @override
  String get comingSoon => 'Coming Soon';

  @override
  String get loginRequiredTitle => 'Login required';

  @override
  String get loginChooseContinue => 'Choose how you want to continue';

  @override
  String get loginAsCustomer => 'Login as Customer';

  @override
  String get loginCustomerSub => 'Book a Fundi near you';

  @override
  String get loginAsFundi => 'Login as Fundi';

  @override
  String get loginFundiSub => 'Manage jobs, requests & portfolio';

  @override
  String get goHome => 'Go Home';

  @override
  String get appearance => 'Appearance';

  @override
  String get system => 'System';

  @override
  String get followDevice => 'Follow device setting';

  @override
  String get light => 'Light';

  @override
  String get lightMode => 'Light mode';

  @override
  String get dark => 'Dark';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get about => 'About';

  @override
  String get version => 'Version';

  @override
  String get contactUs => 'Contact Us';

  @override
  String get termsConditions => 'Terms & Conditions';

  @override
  String get rateApp => 'Rate App';

  @override
  String get others => 'Others';

  @override
  String get welcome => 'Welcome';

  @override
  String get searchHint => 'Search services';

  @override
  String get bannerTitle => 'All your services, one app';

  @override
  String get bannerSubtitle =>
      'Fundis, hama chap chap, osha papo hapo, laundry and more';

  @override
  String get allServices => 'All services';

  @override
  String get noResults => 'No services found';

  @override
  String get adsBannersTitle => 'Ads/Banners';

  @override
  String get adsBannersSubtitle => 'Coming soon — grow with us';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get save => 'Save';

  @override
  String get loading => 'Loading...';

  @override
  String get error => 'Something went wrong';

  @override
  String get notifications => 'Notifications';

  @override
  String get pushNotifications => 'Push Notifications';

  @override
  String get receivePushNotifications => 'Receive push notifications';

  @override
  String get orderUpdates => 'Order Updates';

  @override
  String get orderUpdatesDesc => 'Get notified about your orders and bookings';

  @override
  String get promotions => 'Promotions & Offers';

  @override
  String get promotionsDesc => 'Receive special offers and discounts';

  @override
  String get appUpdates => 'App Updates';

  @override
  String get appUpdatesDesc => 'See the latest app updates';

  @override
  String get privacyData => 'Privacy & Data';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get clearCache => 'Clear Cache';

  @override
  String get clearCacheConfirm =>
      'This will clear temporary files and free up space. Continue?';

  @override
  String get cacheCleared => 'Cache cleared successfully';

  @override
  String get clear => 'Clear';

  @override
  String get helpFeedback => 'Help & Feedback';

  @override
  String get helpCenter => 'Help Center';

  @override
  String get sendFeedback => 'Send Feedback';

  @override
  String get bannerFundiTitle => 'Trusted fundis, near you';

  @override
  String get bannerFundiSubtitle => 'Book verified technicians in a few taps';

  @override
  String get bannerFoodTitle => 'Food & laundry, delivered';

  @override
  String get bannerFoodSubtitle => 'Msosi Chap Chap and Mfua Nguo at your door';

  @override
  String get navSettings => 'Settings';

  @override
  String get settingsSubtitle => 'Language, appearance & more';

  @override
  String get rateAppTitle => 'Rate the app';

  @override
  String get helpCenterDesc => 'Browse help articles';

  @override
  String get faqsDesc => 'Answers to common questions';

  @override
  String get contactUsDesc => 'Reach our support team';

  @override
  String get sendFeedbackDesc => 'Tell us what you think';

  @override
  String get termsConditionsDesc => 'Read our terms of use';

  @override
  String get privacyPolicyDesc => 'How we handle your data';

  @override
  String get aboutDesc => 'About OG Plus';

  @override
  String get faqs => 'FAQs';

  @override
  String get searchFaqs => 'Search FAQs';

  @override
  String get noFaqs => 'No FAQs available yet.';

  @override
  String get couldNotOpen => 'Could not open this link.';

  @override
  String get getInTouch => 'Get in touch';

  @override
  String get getInTouchSub =>
      'We are happy to help. Reach us any way you like.';

  @override
  String get emailWebsite => 'EMAIL & WEBSITE';

  @override
  String get phoneNumbers => 'PHONE NUMBERS';

  @override
  String get whatsappSection => 'WHATSAPP';

  @override
  String get call => 'Call';

  @override
  String get chat => 'Chat';

  @override
  String get email => 'Email';

  @override
  String get phone => 'Phone';

  @override
  String get website => 'Website';

  @override
  String get address => 'Address';

  @override
  String get helpUsImprove => 'Help us improve';

  @override
  String get helpUsImproveSub =>
      'Tell us what you like, what is broken or what you would love to see next.';

  @override
  String get feedbackTypeLabel => 'FEEDBACK TYPE';

  @override
  String get rateAppLabel => 'HOW WOULD YOU RATE THE APP?';

  @override
  String get fullName => 'Full name';

  @override
  String get yourFeedback => 'Your feedback';

  @override
  String get sendFeedbackBtn => 'Send feedback';

  @override
  String get required => 'This field is required';

  @override
  String get validEmail => 'Enter a valid email address';

  @override
  String get suggestion => 'Suggestion';

  @override
  String get bugReport => 'Bug report';

  @override
  String get compliment => 'Compliment';

  @override
  String get other => 'Other';

  @override
  String get tryAgain => 'Try again';

  @override
  String get nothingToShow => 'Nothing to show yet.';

  @override
  String get menu => 'Menu';

  @override
  String get aiAssistant => 'AI Assistant';

  @override
  String get partnerships => 'Partnerships';

  @override
  String get welcomePartnerships => 'Welcome for partnerships';

  @override
  String get featured => 'Featured App\'s';

  @override
  String get partnerApps => 'Partner\'s Apps';

  @override
  String get partnerAppsHint => 'Partner apps will appear here';

  @override
  String get home => 'Home';

  @override
  String get scan => 'Scan';

  @override
  String get aiAgent => 'AI Agent';

  @override
  String get back => 'Back';

  @override
  String get torch => 'Torch';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get scannerHint => 'Point the camera at an app QR code';

  @override
  String get scannerNotOurCode => 'This QR code is not an Og Plus app code.';

  @override
  String get scannerExpired => 'This QR code has expired.';

  @override
  String get scannerInvalid => 'This QR code is not valid.';

  @override
  String get scannerOffline => 'Could not check the code. Check your internet.';

  @override
  String get cameraPermissionTitle => 'Camera permission needed';

  @override
  String get cameraPermissionBody =>
      'Allow camera access in your phone Settings, then try again.';

  @override
  String get cameraUnavailableTitle => 'Camera not available';

  @override
  String get cameraUnavailableBody =>
      'The camera could not be started. Please try again.';

  @override
  String get onboardingWelcomeBody =>
      'One super app, many mini apps. Everything you need in daily life, together in one place.';

  @override
  String get onboardingTrustedHelpTitle => 'Trusted help, near you';

  @override
  String get onboardingTrustedHelpBody =>
      'NearbyFundi connects you with verified technicians and skilled fundis. Book in just a few taps.';

  @override
  String get onboardingFoodTitle => 'Food and deliveries, chap chap';

  @override
  String get onboardingFoodBody =>
      'Order tasty meals with Msosi Chap Chap and get your items delivered fast with Duma App.';

  @override
  String get onboardingEverydayTitle => 'Everyday life, made easy';

  @override
  String get onboardingEverydayBody =>
      'Laundry, car wash, moving, event rides and lost-and-found, each handled by its own mini app.';

  @override
  String get onboardingAllInOneTitle => 'All in one place';

  @override
  String get onboardingAllInOneBody =>
      'Open any mini app from your home screen. More are coming soon, plus an AI Agent to help you along the way.';

  @override
  String get skip => 'Skip';

  @override
  String get next => 'Next';

  @override
  String get getStarted => 'Get started';

  @override
  String get dalaliOnline => 'Dalali Online';

  @override
  String get navApps => 'Apps';

  @override
  String get navAccount => 'Account';

  @override
  String get appsSubtitle => 'Every service in one place';

  @override
  String get accountSubtitle => 'Language and app settings';

  @override
  String get recentApps => 'Recent';

  @override
  String get favoriteApps => 'Favorites';

  @override
  String get seeAll => 'See all';

  @override
  String get filterAll => 'All';

  @override
  String get favoritesHint => 'Long-press any app to add it to your favorites.';

  @override
  String get addedFavorite => 'Added to favorites';

  @override
  String get removedFavorite => 'Removed from favorites';

  @override
  String get noAppsHere => 'No apps here yet';

  @override
  String get categoryFood => 'Food';

  @override
  String get categoryCleaning => 'Cleaning';

  @override
  String get categoryDelivery => 'Delivery';

  @override
  String get categoryPartners => 'Partners';

  @override
  String get navActivity => 'Activity';

  @override
  String get activitySubtitle => 'Bookings and orders from all apps';

  @override
  String get filterActive => 'Active';

  @override
  String get filterDone => 'Completed';

  @override
  String get activityEmptyTitle => 'No activity yet';

  @override
  String get activityEmptySub =>
      'Your bookings, orders and requests from every app will show up here.';

  @override
  String get browseApps => 'Browse apps';
}
